// The welcome tab's notice that this is a modified Strudel, and where its source is
// (AGPL-3.0 sections 5a and 13). Inserted before Strudel's own "about" section.
import { AGPL, BuildLine, Link, SourceLinks } from './woc-notice.jsx';

export default function WocAbout() {
  return (
    <>
      <h3>this version</h3>
      <p>
        This is a modified version of strudel, with GoldenPond and World of Cake built in, by Phil Jones (
        <BuildLine />
        ). Like strudel, it is free software under the <Link href={AGPL}>GNU Affero General Public License</Link>,
        version 3 or later. Its source code, including the changes to strudel: <SourceLinks />.
      </p>
    </>
  );
}
