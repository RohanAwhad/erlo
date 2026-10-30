import { realpathSync } from 'node:fs';
import { relative, resolve } from 'node:path';

// macOS AF_UNIX socket names cannot hold this execution tree's absolute path.
// Only tsx's script cwd gets a shorter spelling of the exact same owned directory.
const root = '/Users/rawhad/1_Projects/personal_projects/superwhisper/.hai-worktrees/INT-009-main-page';
const owned = root + '/logs/hai-build-loop/INT-009/m2-review-r2/t';
if (process.cwd() === root + '/.hai') {
  if (realpathSync(resolve(process.env.TMPDIR)) !== realpathSync(owned)) {
    throw new Error('Unexpected temp directory for validation');
  }
  process.env.TMPDIR = relative(process.cwd(), owned);
  console.log('OWNED_TSX_TMPDIR=' + process.env.TMPDIR);
}
