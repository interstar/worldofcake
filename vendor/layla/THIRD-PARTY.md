# Third-party code in worldofcake-laylagen.jar

`worldofcake-laylagen.jar` is the prebuilt layout generator (`laylagen/`, using layla). Its
own code, and layla's, are AGPL-3.0-or-later with the section 7 permission for EPL
libraries described in the top-level README. It also bundles these libraries, unmodified,
which stay under their own licence, the Eclipse Public License 1.0
([EPL-1.0.html](EPL-1.0.html)):

| Library | Version | Source |
|---|---|---|
| Clojure | 1.11.1 | https://github.com/clojure/clojure/tree/clojure-1.11.1 |
| clojure/spec.alpha | 0.3.218 | https://github.com/clojure/spec.alpha/tree/v0.3.218 |
| clojure/core.specs.alpha | 0.2.62 | https://github.com/clojure/core.specs.alpha/tree/v0.2.62 |
| instaparse | 1.5.0 | https://github.com/Engelberg/instaparse/tree/da886e71a4afa80f8b83d1d67f058b2f02cdc0e3 (the commit the 1.5.0 JAR records; there is no tag) |

Copyright in those libraries belongs to their authors (Clojure: Rich Hickey and
contributors; instaparse: Mark Engelberg and contributors). They are provided without
warranty; any warranty or liability offered with this JAR is offered by its distributor
alone, not by the libraries' contributors.
