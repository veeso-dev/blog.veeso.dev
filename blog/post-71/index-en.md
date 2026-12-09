---
date: "2026-12-09 12:00:00 Europe/Rome"
title: "From semantic search to an offline natural-language runtime"
description: "The esp-agent roadmap: how the project is going to evolve in the next few months"
author: "veeso"
featured_image: featured.jpeg
category: embedded-ai
reading_time: "15"
---

## Understanding static embedding models

When I first started working on [esp-agent](https://github.com/veeso/esp-agent), I immediately started playing around with static embedding models without really understanding how different they were from the LLMs I was used to working with.

This wasn't much of a problem while I was building the prototype, but now that I want to understand where I can take this project, I need to understand how the engine beneath it actually works. Otherwise, how am I supposed to know what the library can do?

![Static embedding models vs LLMs](embeddings_llm_comparison.webp)

Both models start with a process called **tokenization**. A tokenizer splits the input text into tokens, which can be words or parts of words, and maps them to numerical IDs. These IDs are then used to look up vectors in an embedding table. So far, the two approaches are quite similar.

What happens next, however, is very different.

In a typical generative LLM, the token embeddings go through several layers of a neural network. The representation of each token changes depending on its context. The model can then predict a probability distribution over the vocabulary for the next token. By repeatedly selecting a token and feeding it back into the model, we can generate text.

With a static embedding model such as [Potion-base-2M](https://huggingface.co/minishlab/potion-base-2M), the vector associated with a token is always the same, regardless of the sentence it appears in. To get a representation of the entire sentence, esp-agent averages the vectors of its retained tokens (a process called mean pooling). The resulting vector can also be normalized.

The interesting thing about this vector is that we can compare it with another vector to estimate how semantically similar two sentences are. For instance, "turn off the lights" and "switch the lights off" should be relatively close in the embedding space, even though the sentences are different. We can measure that proximity using cosine similarity.

But there's a catch. What happens if I embed "move from A to B" and "move from B to A"? Assuming the tokenizer produces the same tokens in a different order, I get essentially the same vector. The meaning of the command has changed completely, but mean pooling has discarded the information I need to distinguish the two.

Another important difference is that Potion doesn't have a mechanism for predicting the next token. I can't simply ask it to generate text. If I want to do that, I'll need something else on top of the embedding model.

While this model may seem not really powerful to you, in the embedded ecosystem it can actually implement very interesting applications for smart homes, robotics, industrial maintenance, and diagnostics.

## Where we can go from here

Once I understood how this kind of model works, I started wondering how far I could take esp-agent without necessarily changing the model itself.

I decided to work in two directions:

- What can I do today with the models I already have? This is the **engineering** part of the project.
- What else could I do if I started experimenting with the models themselves and training small neural networks? This is the **research** part.

But where do I draw the line? After all, this is still a library meant to run on microcontrollers or low-powered SBCs. I'm not trying to provide ChatGPT on an ESP32.

These are the kinds of applications I want to focus on:

| Application            | Representative interaction                                                    |
| ---------------------- | ----------------------------------------------------------------------------- |
| Smart home             | "Dim the bedroom lights to 30% for ten minutes."                              |
| Industrial maintenance | "What does E42 mean and how do I clear it?"                                   |
| Robotics               | "Move the object from station A to station B."                                |
| Edge diagnostics       | Group repeated textual fault reports and route them to the correct subsystem. |

What I want is for firmware to understand natural language locally. I don't want the library to decide whether a machine is safe to operate, though. That's still the firmware's job.

Speech recognition and synthesis are also outside the scope of this project, even if they could potentially work together. If you're interested in this, you can check out my [ESP32 smart home PoC project](https://github.com/veeso/esp-smarthome-poc).

All the Rust APIs you'll see in this article are examples of what I'd like to expose. They're not necessarily available in esp-agent today, and the signatures may change during development.

## Engineering

The nice thing about this part is that **none of it requires me to train a new model**. Most of the work consists of figuring out how to combine semantic similarity with conventional software.

I also want to keep the library modular. If all you need is semantic search, there's no reason you should have to include a dialogue manager in your firmware (i.e., everything is _feature-gated_). The core should remain suitable for `no_std` environments, with explicit limits on memory and processing work.

### Semantic classification and routing

Semantic search is useful even when there is no document to search.

Suppose I receive a textual fault report and want to know which subsystem should handle it.

I could associate several example sentences with each category and classify the input by comparing its embedding with those examples.

```rust
let mut classifier = SemanticClassifier::new(&embedder);
classifier.add_examples(Fault::Mechanical, &["motor noise", "bearing vibration"])?;
classifier.add_examples(Fault::Electrical, &["short circuit", "voltage drop"])?;
let ranked = classifier.classify("The bearing is making a strange noise", 2)?;
// ranked[0].label is the candidate route, not a safety decision.
```

### Knowing when not to match

One problem with nearest-neighbor search is that even a completely unrelated sentence can have a nearest neighbor.

I want esp-agent to be able to reject an input or ask for clarification instead of always returning a match. The decision can account for the similarity score and the distance from the next candidate, as well as how much of the input the tokenizer recognizes.

A similarity score is not a probability, and the thresholds below are just examples.

```rust
let policy = MatchPolicy::new()
    .min_similarity(0.35)
    .min_margin(0.08)
    .min_known_token_ratio(0.5);
match classifier.decide("something unexpected", &policy)? {
    MatchDecision::Matched(hit) => show_candidate(hit),
    MatchDecision::Ambiguous(hits) => ask_for_clarification(hits),
    MatchDecision::Unknown(reason) => report_unsupported(reason),
}
```

### Entity resolution

If I say "turn off the lamp by the couch", the firmware needs to know which lamp I mean.

esp-agent already has target catalogs, and I want to extend them so that entities can be resolved through aliases or semantic descriptions within a given scope.

If two lamps match, the library should ask rather than pick one arbitrarily. Catalog changes must invalidate cached representations.

```rust
let mut resolver = EntityResolver::new(&embedder, &catalog, policy);
let result = resolver.resolve("the lamp by the couch", ResolveScope::Room(living_room))?;
// Matched(TargetId), Ambiguous(candidate IDs), or Unknown.
```

### Grouping textual events

Imagine a machine reporting the same fault in slightly different words over and over again.

We could group these reports by semantic similarity and keep a count of how often the problem occurs.

The number of groups must be bounded, and exact error codes and severity must remain separate from the semantic comparison so that critical events are not hidden.

```rust
let mut groups = EventGroups::new(&embedder, GroupConfig::new(16, 0.75))?;
let id = groups.observe("bearing vibration above limit", Severity::Warning)?;
let summary = groups.summary(id)?;
// summary.count and summary.representative; threshold is illustrative.
```

### Document ingestion and chunking

If I want to put a maintenance manual on a device, embedding the whole manual as one vector isn't particularly useful.

I want to provide a chunker that splits text into smaller passages according to the tokenizer budget, preferably on the host.

Each passage should retain its position in the original document so that search results can be traced back to the source. Parsing PDFs is not something I want the firmware library to do.

```rust
let chunker = Chunker::new(&embedder, ChunkConfig::new(96, 16))?;
for passage in chunker.split(manual_id, manual_text)? {
    knowledge.insert(passage.text, passage.metadata);
}
```

### Contextual search and metadata filtering

What if two revisions of the same machine have different procedures for clearing E42?

Semantic similarity alone cannot tell me which manual applies to the machine in front of me.

I want to filter knowledge by explicit metadata before ranking the results. If no passage satisfies the filter, the library should return no results rather than search the wrong manual.

```rust
let query = SearchQuery::new("How do I clear it?", 3)
    .filter(|m: &PassageMeta| m.model == state.model && m.error_code == state.error);
let hits = agent.search(query)?;
```

### Hybrid search

Embeddings are great when the user describes something in different words, but not necessarily when searching for an exact error code. E42 and E43 might be semantically close despite referring to completely different faults.

I want to combine lexical search with semantic search, keeping exact identifiers useful without losing the ability to match paraphrases. The lexical index should be optional because it also costs memory.

```rust
let search = HybridSearch::new(&agent, &lexical_index);
let hits = search.query(SearchQuery::new("E42 motor overheat", 5), &fusion_config)?;
// Each hit includes provenance and semantic/lexical evidence.
```

### Reranking and evidence extraction

Returning an entire passage is not always what I want from a manual assistant.

I want to rerank a small set of retrieved passages and extract the relevant original sentences using deterministic rules and similarity.

The answer must retain its source and any necessary safety conditions. This is still retrieval, not text generation.

```rust
let candidates = agent.search(SearchQuery::new("When does the motor shut down?", 8))?;
let evidence = EvidenceExtractor::new(&embedder)
    .extract("When does the motor shut down?", &candidates, EvidenceLimits::new(2, 256))?;
// Evidence contains original text slices, source IDs, byte ranges and scores.
```

### Precomputed knowledge indexes

Why should an ESP32 embed the same manual every time it boots?

I want to build knowledge indexes on a computer and load them directly from flash on the device, borrowing mapped data where the hardware permits it.

The artifact must be validated and tied to the exact model and embedding configuration used to build it.

```rust
let bytes: &'static [u8] = include_bytes!("manual.espknowledge");
let store = PackedKnowledge::from_bytes(bytes, &embedder, &payload_codec)?;
let agent = Agent::from_store(&store)?;
let hits = agent.search(SearchQuery::new("What does E42 mean?", 3))?;
```

### Structured commands and slot filling

Recognizing that the user wants to set a temperature is only part of the problem.

The firmware also needs the actual temperature and possibly a duration. esp-agent already supports typed command parsing, but I want to generalize it so that incomplete commands explicitly report which values are missing.

Values must come from the input or explicit context, and invalid values must be rejected before dispatch.

```rust
let proposal = parser.parse("Set the bedroom to 22 degrees for two hours", &catalog)?;
match proposal {
    Parsed::Complete(command) => review(command),
    Parsed::Incomplete { draft, missing } => ask_for_slots(draft, missing),
    Parsed::Rejected(reason) => report_invalid(reason),
}
// Complete command: SetTemperature { target, degrees: 22, duration: 7200s }.
```

### Dialogue state

If I say "set the bedroom temperature" and the device asks me for a value, I should be able to reply "22 degrees" without repeating the entire command.

I want to extend the existing conversation support with bounded pending command state.

Canceling a request or changing the relevant device state must not leave stale arguments available for a later command.

```rust
let mut session = Dialogue::builder(parser).max_pending_slots(4).build();
let first = session.advance("Set the bedroom temperature", &state)?;
// NeedSlot(Temperature)
let next = session.advance("22 degrees", &state)?;
// Ready(typed command proposal), not an implicit hardware operation.
```

### Action proposals and workflows

I would like to support requests such as "stop the pump, then close the inlet".

This doesn't mean letting an embedding model invent a plan. The library should propose a bounded sequence of supported typed actions, and the firmware should validate it before execution. If a step fails, the remaining steps should stop by default.

Physical effects cannot simply be rolled back like a database transaction.

```rust
let plan = planner.propose("Stop the pump, then close the inlet", &state)?;
let approved = policy.validate(plan, &state, &operator)?;
let report = executor.run(approved, &mut firmware)?;
// Firmware rechecks interlocks at execution time and records each outcome.
```

### Natural language responses without an LLM

Do I really need a generative model to tell the user that the motor is overheating?

If the firmware already knows the temperature and the configured limit, I can produce a useful response with a template.

I want structured responses and an optional deterministic renderer that can write into a bounded buffer.

The renderer must never report an operation as successful before the firmware confirms it.

```rust
let response = Response::status(MotorStatus { temperature: 85, threshold: 70 });
let mut output = String::new();
renderer.render(&response, Locale::En, &mut output)?;
// "The motor temperature is 85°C, 15°C above the configured limit."
```

## Research

This is the part where things get a bit more experimental. I want to understand how much natural language understanding we can get out of static embeddings if we combine them with small, task-specific neural networks. I also want to make the embedding model itself smaller, rather than trying to squeeze an existing LLM onto an ESP32.

Training will happen on a computer. Inference is what needs to run on the microcontroller. And if an experiment shows that conventional software does a better job within the same resource budget, that's a useful result too. I don't want the engineering roadmap to depend on these experiments succeeding.

### Training small classifiers on top of embeddings

Instead of comparing a sentence against examples, what if I train a small neural network to classify its embedding?

With a 64-dimensional input, a hidden layer of 32 units and 20 output classes, a simple MLP would need only 2,740 parameters including biases, or about 10.7 KiB in F32, excluding the existing embedding model.

I want to compare this with prototype-based classification while keeping Potion frozen.

```rust
let head = IntentHead::from_bytes(include_bytes!("intents.bin"), &embedder)?;
let prediction = head.predict("The motor makes a rattling noise", &mut scratch)?;
// Ranked class IDs and scores; application policy decides acceptance.
```

### Understanding token order

Remember the example of moving from A to B versus B to A? Instead of averaging the token vectors immediately, I want to retain their order and original text offsets and feed them into a small sequence model.

I'll start with simple position-aware approaches before experimenting with CNNs or GRUs. The goal is to identify argument roles and negation without asking pooled embeddings to recover information they no longer contain.

```rust
let sequence = embedder.encode_sequence("Move the object from A to B", &mut sequence_scratch)?;
let frame = semantic_parser.parse(sequence, &mut inference_scratch)?;
// Proposed: intent = Move, source span = "A", destination span = "B".
let command = firmware_schema.validate(frame, &catalog)?;
```

### Extractive question answering

Suppose the manual says that the normal operating temperature is 70°C but the motor shuts down at 85°C. If I ask when it shuts down, I want the answer to be 85°C, not just the entire paragraph.

I want to train a small model that takes a question and a retrieved passage and predicts the answer span within that passage, or abstains if there is no answer. It should return the original text with its source and necessary context.

```rust
let passages = agent.search(SearchQuery::new("At what temperature does the motor shut down?", 3))?;
let answer = extractor.answer("At what temperature does the motor shut down?", &passages, &mut scratch)?;
match answer {
    Answer::Span(evidence) => show(evidence.text, evidence.source), // e.g. "85°C"
    Answer::NoAnswer => show_no_answer(),
}
```

### Learning how to construct responses

Between hardcoded templates and free-form text generation, there is quite a bit of room for experimentation. A small learned component could select a response template or decide which verified facts to include and in what order.

The actual values would still be inserted by deterministic software. I want to see whether this makes responses more useful than the engineering baseline without compromising factual correctness.

```rust
let facts = ResponseFacts::from_evidence(&answer, &device_state)?;
let plan = response_planner.plan(question, &facts, &mut scratch)?;
let checked = grammar.validate(plan, &facts)?;
renderer.render_plan(checked, &facts, Locale::En, &mut writer)?;
// Exact numbers and identifiers are copied from validated facts.
```

### Can we actually generate text?

This is probably the most exploratory part of the project.I want to find out whether Potion embeddings can help condition a small autoregressive decoder trained to generate short domain-specific responses.

This would require training a decoder, not reversing an embedding. One problem is the output vocabulary: projecting a 64-dimensional hidden state onto Potion’s full vocabulary would already require 1,889,792 weights before biases.

A restricted 1,000-token output vocabulary would reduce that to 64,000 weights. Whether the resulting model is useful enough on a microcontroller is something I want to measure, not assume. Generated text must remain experimental unless it can be adequately verified.

```rust
let generator = TinyGenerator::from_bytes(decoder_bytes, &embedder)?;
let input = GenerationInput::new(question, &verified_evidence, &facts);
let outcome = generator.generate_into(input, GenerationLimits::new(32), &mut scratch, &mut writer)?;
// Candidate text is not an authoritative instruction or action result.
```

### Quantizing Potion

The current packed model uses F32 weights. Do I actually need 32 bits to represent each value? I want to compare F16 storage and INT8 quantization against the original model, measuring the impact on downstream quality and on-device performance. Smaller weights don't necessarily mean faster inference, especially if the processor has to dequantize them during pooling. The packer and loader will need to support the new formats.

### Building a smaller Potion model for embedded systems

One of my main goals for this research is to develop and publicly release a Potion-derived static embedding model specifically optimized for embedded devices. Quantization is only one part of that.

I also want to investigate reducing the vocabulary and the embedding dimensionality.

For example, a vocabulary of 5,000 tokens with 32-dimensional INT8 embeddings would require only 160,000 bytes for the table itself, excluding tokenizer data and quantization metadata. That is an experiment, not a promised model size.

I cannot simply delete arbitrary rows or columns: the tokenizer and embedding table must stay aligned, and dimension reduction needs to preserve useful semantic relationships through projection or distillation. Any dependent indexes must be rebuilt.

I want to publish the resulting model with reproducible benchmarks and compatible licensing if the experiments produce a useful candidate on Hugging Face.

## Conclusions

When I started esp-agent, I mostly wanted to see whether I could use semantic search to control devices with natural language on an ESP32. The more I look into static embedding models, the more I realize how much of the problem can actually be solved in software without a generative model.

Over the next few months, I want to turn esp-agent into something that can be used to build real offline natural language interfaces for embedded systems. In parallel, I want to find out where the limits of this approach are and, hopefully, release a smaller Potion-derived model that makes it practical on more devices.

I don't know yet whether generating useful text on an ESP32 with this approach will be worth the cost. That's precisely why I want to research it. I'd rather publish a benchmark showing that an idea doesn't work than claim that it works because I managed to get a nice demo out of it.

And even if the generative experiments go nowhere, there's still a lot we can do today with the models we already have.

If you're interested in following the development or contributing, the project is available on [GitHub](https://github.com/veeso/esp-agent).
