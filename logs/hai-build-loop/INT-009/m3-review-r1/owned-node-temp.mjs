import { realpathSync } from 'node:fs';
import { relative, resolve } from 'node:path';

const root = '/Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page';
const owned = root + '/logs/hai-build-loop/INT-009/m3-review-r1/t';
if (process.cwd() === root + '/.hai') {
  if (realpathSync(resolve(process.env.TMPDIR)) !== realpathSync(owned)) {
    throw new Error('Unexpected validation temp ownership');
  }
  process.env.TMPDIR = relative(process.cwd(), owned);
  console.log('OWNED_TSX_TEMP_RESOLVED=true');
}
