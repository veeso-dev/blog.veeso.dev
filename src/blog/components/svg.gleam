//// SVG icon components for social media and feather icons.

import blog/components
import lustre/attribute
import lustre/element.{type Element}
import lustre/element/html
import lustre/element/svg

/// X (formerly Twitter) social media icon.
pub fn x(size: Int) -> Element(msg) {
  svg.svg(
    [
      attribute.attribute("viewBox", "0 0 24 24"),
      attribute.width(size),
      attribute.height(size),
      attribute.attribute("fill", "none"),
      attribute.attribute("stroke", "currentColor"),
      attribute.attribute("stroke-width", "2"),
      attribute.attribute("stroke-linecap", "round"),
      attribute.attribute("stroke-linejoin", "round"),
      attribute.class("inline"),
      theme_classes(),
    ],
    [
      svg.polygon([
        attribute.attribute("points", "21.3,21.1 9.9,2.9 2.7,2.9 14.1,21.1"),
      ]),
      svg.line([
        attribute.attribute("x1", "2.7"),
        attribute.attribute("y1", "21.1"),
        attribute.attribute("x2", "9.9"),
        attribute.attribute("y2", "14.5"),
      ]),
      svg.line([
        attribute.attribute("x1", "14.1"),
        attribute.attribute("y1", "9.5"),
        attribute.attribute("x2", "21.3"),
        attribute.attribute("y2", "2.9"),
      ]),
    ],
  )
}

/// Telegram social media icon.
pub fn telegram(size: Int) -> Element(msg) {
  svg.svg(
    [
      attribute.attribute("viewBox", "0 0 32 32"),
      attribute.width(size),
      attribute.height(size),
      attribute.attribute("fill", "currentColor"),
      attribute.class("inline"),
      theme_classes(),
    ],
    [
      svg.path([
        attribute.attribute(
          "d",
          "M22.122 10.04h.022c.209 0 .403.065.562.177l-.003-.002a.632.632 0 0 1 .213.403v.003a2.553 2.553 0 0 1 .024.598v-.009c-.225 2.369-1.201 8.114-1.697 10.766-.21 1.123-.623 1.499-1.023 1.535-.869.081-1.529-.574-2.371-1.126-1.318-.865-2.063-1.403-3.342-2.246-1.479-.973-.52-1.51.322-2.384.221-.23 4.052-3.715 4.127-4.031a.308.308 0 0 0-.07-.265.34.34 0 0 0-.185-.053.364.364 0 0 0-.128.024l.002-.001q-.198.045-6.316 4.174a2.805 2.805 0 0 1-1.619.599h-.006a10.542 10.542 0 0 1-2.401-.573l.074.024c-.938-.306-1.683-.467-1.619-.985q.051-.404 1.114-.827 6.548-2.853 8.733-3.761a22.627 22.627 0 0 1 5.429-2.01l.157-.031zM15.93 1.025C7.628 1.045.905 7.78.905 16.085c0 8.317 6.742 15.06 15.06 15.06s15.06-6.742 15.06-15.06c0-8.305-6.723-15.04-15.023-15.06H15.93z",
        ),
      ]),
    ],
  )
}

/// WhatsApp social media icon.
pub fn whatsapp(size: Int) -> Element(msg) {
  svg.svg(
    [
      attribute.attribute("viewBox", "0 0 30.667 30.667"),
      attribute.width(size),
      attribute.height(size),
      attribute.attribute("fill", "currentColor"),
      attribute.class("inline"),
      theme_classes(),
    ],
    [
      svg.path([
        attribute.attribute(
          "d",
          "M30.667 14.939c0 8.25-6.74 14.938-15.056 14.938a15.1 15.1 0 01-7.276-1.857L0 30.667l2.717-8.017a14.787 14.787 0 01-2.159-7.712C.559 6.688 7.297 0 15.613 0c8.315.002 15.054 6.689 15.054 14.939zM15.61 2.382c-6.979 0-12.656 5.634-12.656 12.56 0 2.748.896 5.292 2.411 7.362l-1.58 4.663 4.862-1.545c2 1.312 4.393 2.076 6.963 2.076 6.979 0 12.658-5.633 12.658-12.559C28.27 8.016 22.59 2.382 15.61 2.382zm7.604 15.998c-.094-.151-.34-.243-.708-.427-.367-.184-2.184-1.069-2.521-1.189-.34-.123-.586-.185-.832.182-.243.367-.951 1.191-1.168 1.437-.215.245-.43.276-.799.095-.369-.186-1.559-.57-2.969-1.817-1.097-.972-1.838-2.169-2.052-2.536-.217-.366-.022-.564.161-.746.165-.165.369-.428.554-.643.185-.213.246-.364.369-.609.121-.245.06-.458-.031-.643-.092-.184-.829-1.984-1.138-2.717-.307-.732-.614-.611-.83-.611-.215 0-.461-.03-.707-.03s-.646.089-.983.456-1.291 1.252-1.291 3.054c0 1.804 1.321 3.543 1.506 3.787.186.243 2.554 4.062 6.305 5.528 3.753 1.465 3.753.976 4.429.914.678-.062 2.184-.885 2.49-1.739.308-.858.308-1.593.215-1.746z",
        ),
      ]),
    ],
  )
}

/// Feather icon placeholder replaced by feather.replace() at runtime.
pub fn feather_icon(name: String) -> Element(msg) {
  html.i([attribute.attribute("data-feather", name)], [])
}

fn theme_classes() -> attribute.Attribute(msg) {
  components.classes(["text-brand", "dark:text-white"])
}
