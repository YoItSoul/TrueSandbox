// The game itself speaks the Debug Adapter Protocol, so all this
// extension does is tell VS Code which port to connect to.
const vscode = require("vscode");

function activate(context) {
  context.subscriptions.push(
    vscode.debug.registerDebugAdapterDescriptorFactory("truesandbox", {
      createDebugAdapterDescriptor(session) {
        return new vscode.DebugAdapterServer(session.configuration.port || 21110, "127.0.0.1");
      },
    })
  );
}

module.exports = { activate };
