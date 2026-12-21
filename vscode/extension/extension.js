// Status-bar buttons that run the ISE tasks from vscode/tasks.json (the single definition of the build),
// and keep the ISE project (*.xise) in sync with the workspace's Verilog files via ise-xise-sync.
const vscode = require('vscode');
const os = require('os');
const { execFile } = require('child_process');

const BUTTONS = [
  { command: 'ise.build', text: '$(check) XST Build', priority: 101,
    tooltip: 'Synthesize the open Verilog file (as top module) with XST',
    task: 'ISE: XST synthesize (current file = top module)' },
  { command: 'ise.test', text: '$(beaker) ISim Test', priority: 100,
    tooltip: 'Build and run the open Verilog file (as testbench top) in ISim',
    task: 'ISE: ISim run (current file = testbench top)' },
  { command: 'ise.upload', text: '$(cloud-upload) Upload', priority: 99, anyFile: true,
    tooltip: 'Download build/out/top_s3e1600.bit to the FPGA with iMPACT (build/program.sh)',
    task: 'ISE: iMPACT upload (build/program.sh)' },
];

// Add the workspace's .v files to its ISE project; a no-op when there is no .xise.
function syncProject() {
  const folder = vscode.workspace.workspaceFolders && vscode.workspace.workspaceFolders[0];
  if (!folder) return;
  execFile(os.homedir() + '/.local/bin/ise-xise-sync', [], { cwd: folder.uri.fsPath }, (err) => {
    if (err) vscode.window.showWarningMessage('ISE project sync failed: ' + err.message);
  });
}

exports.activate = (ctx) => {
  syncProject();
  const watcher = vscode.workspace.createFileSystemWatcher('**/*.v', false, true, false); // create + delete
  watcher.onDidCreate(syncProject);
  watcher.onDidDelete(syncProject);
  ctx.subscriptions.push(watcher);

  for (const b of BUTTONS) {
    ctx.subscriptions.push(vscode.commands.registerCommand(b.command, async () => {
      const editor = vscode.window.activeTextEditor;
      if (!b.anyFile && (!editor || !editor.document.fileName.endsWith('.v'))) {
        vscode.window.showWarningMessage('Open the Verilog file (top module or testbench) first.');
        return;
      }
      await vscode.workspace.saveAll(false);
      syncProject();
      vscode.commands.executeCommand('workbench.action.tasks.runTask', b.task);
    }));
    const item = vscode.window.createStatusBarItem(vscode.StatusBarAlignment.Left, b.priority);
    item.text = b.text;
    item.tooltip = b.tooltip;
    item.command = b.command;
    item.show();
    ctx.subscriptions.push(item);
  }
};
