// Shown each time someone opens this build in a new tab (not on reloads of the same tab): what
// it is (a modified Strudel, not the official one), who made it and when, its licence, and where
// its source is. The same facts stay in the welcome tab ("this version").
import { useEffect, useRef, useState } from 'react';
import { AGPL, BuildLine, Link, STRUDEL_SITE, STRUDEL_SOURCE } from './woc-notice.jsx';

// sessionStorage belongs to one tab: it survives reloads and starts empty in a new tab.
const SEEN_KEY = 'woc-welcome-seen';

function seenInThisTab() {
  try {
    return sessionStorage.getItem(SEEN_KEY) === '1';
  } catch {
    return false;
  }
}

export default function WocWelcome() {
  const [open, setOpen] = useState(false);
  const button = useRef(null);
  // Decided after mounting, in the browser, not while rendering.
  useEffect(() => setOpen(!seenInThisTab()), []);
  useEffect(() => {
    if (!open) return;
    button.current?.focus();
    const onKey = (e) => e.key === 'Escape' && close();
    window.addEventListener('keydown', onKey);
    return () => window.removeEventListener('keydown', onKey);
  }, [open]);

  function close() {
    try {
      sessionStorage.setItem(SEEN_KEY, '1');
    } catch {
      // Storage blocked: it shows again on reload, which is harmless.
    }
    setOpen(false);
  }

  if (!open) return null;
  return (
    <div
      className="fixed inset-0 z-[2000] flex items-center justify-center bg-black/60 p-4"
      onClick={(e) => e.target === e.currentTarget && close()}
    >
      <div
        role="dialog"
        aria-modal="true"
        aria-labelledby="woc-welcome-title"
        className="max-w-lg w-full max-h-full overflow-y-auto rounded-md border border-muted bg-background text-foreground p-5 font-sans text-sm space-y-3 shadow-lg"
      >
        <h2 id="woc-welcome-title" className="text-lg font-bold">
          Strudel (Gilbert Lister Remix)
        </h2>
        <p>
          This is a copy of <Link href={STRUDEL_SITE}>Strudel</Link>, the live-coding music environment,{' '}
          <b>
            modified by <Link href="https://gilbertlisterresearch.com">Gilbert Lister Research</Link>
          </b>{' '}
          (<BuildLine />).
        </p>
        <div>
          <p>It has been patched with two extra sets of features:</p>
          <ul className="list-disc pl-5 mt-1 space-y-1">
            <li>
              Goldenpond: a little language for chord progressions and riffs. See the{' '}
              <Link href="https://gilbertlisterresearch.com/goldenpond.html">Goldenpond site</Link>.
            </li>
            <li>
              World of Cake: a collection of experimental interactive sequencers, including Gbloink! See the{' '}
              <Link href="https://gilbertlisterresearch.com/worldofcake.html">World of Cake site</Link>.
            </li>
          </ul>
        </div>
        <p>
          This fork, like Strudel itself, Goldenpond and World of Cake, is free software under the{' '}
          <Link href={AGPL}>GNU Affero General Public License</Link> (AGPL), version 3 or later. To build your own
          version of these libraries and apps, including this version of Strudel with the apps patched in, see the
          Goldenpond repo on <Link href="https://github.com/interstar/golden-pond">GitHub</Link> or{' '}
          <Link href="https://gitlab.com/interstar/goldenpond">GitLab</Link>, and the World of Cake repo on{' '}
          <Link href="https://github.com/interstar/worldofcake/">GitHub</Link> or{' '}
          <Link href="https://gitlab.com/interstar/world-of-cake">GitLab</Link>.
        </p>
        <p>
          <strong>Official Strudel</strong> can be found at <Link href={STRUDEL_SITE}>strudel.cc</Link>, and its
          source at <Link href={STRUDEL_SOURCE}>codeberg.org/uzu/strudel</Link>.
        </p>
        <p className="opacity-75">This appears whenever the page is opened in a new tab; the same is in the welcome tab, under "this version".</p>
        <div className="flex justify-end">
          <button
            ref={button}
            onClick={close}
            className="px-4 py-1 rounded border border-muted hover:bg-lineHighlight"
          >
            Start
          </button>
        </div>
      </div>
    </div>
  );
}
