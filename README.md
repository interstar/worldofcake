## World of Cake

A Haxe/C++ framework for writing experimental music sequencers.

In particular for writing generative simulations and interactive worlds that emit musical events.

The framework and the sequencers are largely written in the [Haxe language](https://haxe.org/). This was chosen because of its ability to compile to many other languages and platforms. Especially C++, JS, Java and Python.

WoC's main targets are currently :
* [OpenFL](https://www.openfl.org/). A Haxe graphics toolkit in which we can prototype the interactivity. From Haxe/OpenFL we can also compile to browser-ready JS.
* [JUCE](https://juce.com/) / VST. JUCE is the standard C++ framework for writing VST plugins for DAWs such as FL Studio and Ableton.
* [VCV Rack](https://vcvrack.com/). Rack is a popular open-source virtual modular synthesizer. Again, the framework uses C++. 

* [Strudel](https://strudel.cc/), the live-coding environment in the browser: [`for-distribution/strudel`](for-distribution/strudel/README.md) builds a Strudel with the WoC worlds (and [GoldenPond](https://github.com/interstar/golden-pond)) built in, whose patterns can play and read them.

In future we will be looking into some of the new browser-based DAWs 

 

See the [architecture overview](docs/architecture.md) for architectural overview


`core/` holds shared code (Haxe framework under `core/haxe/`, native C++ bridge under `core/native/`); each app lives in a vertical slice under `apps/<app>/` (`haxe/`, `native/`, `openfl/`, `juce/`, `rack/`, `test/`).

Each app declares the targets it is built for in `apps/<app>/manifest.edn`; the build scripts read the manifests, so adding or removing an app folder needs no other change (see [docs/WRITING_WOC_APPS.md](docs/WRITING_WOC_APPS.md)). `for-distribution/` holds distributions that combine WoC with other projects: currently Strudel.

Target-specific shared infrastructure lives under `core/<target>/` (`openfl/`, `juce/`, `rack/`); fetched SDK caches live under `cache/`. 



I'm putting this on github and gitlab just to have a public URL for the code right now. It is not very well documented, so get in touch if you're interested in working with WoC.

### AI Disclosure

This code is written with AI. This codebase has been touched by Codex, Claude, DeepSeek and Cursor.  I, as human overseer, pay close attention to the data-structures and the interfaces between the modules. I am on top of the overall architecture of the system. But I do not review every individual line of code.

## Licence

Copyright (C) 2025–2026 Phil Jones.

World of Cake is free software: you can redistribute it and/or modify it under the terms of
the GNU Affero General Public License as published by the Free Software Foundation,
either version 3 of the License, or (at your option) any later version. It is
distributed in the hope that it will be useful, but WITHOUT ANY WARRANTY; without even
the implied warranty of MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See
[LICENSE](LICENSE) for the full text.

**Additional permission under GNU AGPL version 3 section 7.** If you modify this
Program, or any covered work, by linking or combining it with Clojure, ClojureScript,
instaparse, or any other library licensed under the Eclipse Public License version 1.0
or 2.0 (or a modified version of such a library), containing parts covered by the terms
of that licence, the licensors of this Program grant you additional permission to convey
the resulting work. Corresponding Source for a non-source form of such a combination
shall include the source code for the parts of those libraries used as well as that of
the covered work.

That permission is for the layout generator (`laylagen/`) and its prebuilt JAR
(`vendor/layla/worldofcake-laylagen.jar`), which are written in Clojure and bundle
Clojure and instaparse; see [vendor/layla/THIRD-PARTY.md](vendor/layla/THIRD-PARTY.md).
The apps themselves don't use them.

Other third-party parts keep their own licences: the DejaVu Sans font
([vendor/fonts/DejaVuSans-LICENSE.txt](vendor/fonts/DejaVuSans-LICENSE.txt)), and the SDKs
fetched at build time (JUCE, VCV Rack SDK, Haxe, hxcpp, OpenFL, Lime), none of which are
in this repo.
