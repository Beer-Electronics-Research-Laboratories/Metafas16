// Status-bar buttons that run the ISE tasks from vscode/tasks.json (the single definition of the build).
const vscode = require('vscode');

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

exports.activate = (ctx) => {
  for (const b of BUTTONS) {
    ctx.subscriptions.push(vscode.commands.registerCommand(b.command, async () => {
      const editor = vscode.window.activeTextEditor;
      if (!b.anyFile && (!editor || !editor.document.fileName.endsWith('.v'))) {
        vscode.window.showWarningMessage('Open the Verilog file (top module or testbench) first.');
        return;
      }
      await vscode.workspace.saveAll(false);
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
