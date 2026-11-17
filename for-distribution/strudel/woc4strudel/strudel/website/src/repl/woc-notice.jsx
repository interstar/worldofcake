// What this build must say about itself (AGPL-3.0 sections 5a and 13): that it is a modified
// Strudel, by whom and when, its licence, and where its source is. Shared by the first-visit
// popup (WocWelcome.jsx) and the welcome tab's "this version" section (WocAbout.jsx).
import { strudelCommit, built } from './woc-build-info.mjs';

// Where the source of this modified version lives. It must really be there before a build is
// deployed: World of Cake (including this integration, for-distribution/strudel) and GoldenPond.
export const SOURCES = [
  ['World of Cake', 'https://github.com/interstar/worldofcake'],
  ['GoldenPond', 'https://github.com/interstar/golden-pond'],
];
export const STRUDEL_SOURCE = 'https://codeberg.org/uzu/strudel';
export const STRUDEL_SITE = 'https://strudel.cc/';
export const AGPL = 'https://www.gnu.org/licenses/agpl-3.0.html';

export function Link({ href, children }) {
  return (
    <a href={href} target="_blank" rel="noopener noreferrer" className="underline">
      {children}
    </a>
  );
}

/** "Built <date> from strudel commit <sha>." */
export function BuildLine() {
  return (
    <>
      built {built} from strudel commit {strudelCommit.slice(0, 10)}
    </>
  );
}

/** The source links, comma separated. */
export function SourceLinks() {
  return SOURCES.map(([name, url], i) => (
    <span key={name}>
      {i > 0 && ', '}
      <Link href={url}>{name}</Link>
    </span>
  ));
}
