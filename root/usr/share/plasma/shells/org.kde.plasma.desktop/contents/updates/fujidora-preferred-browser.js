// Replace Fedora's initial Firefox panel pin without resetting other launchers.
var allPanels = panels();
for (var i = 0; i < allPanels.length; i++) {
    var widgets = allPanels[i].widgets();
    for (var j = 0; j < widgets.length; j++) {
        var widget = widgets[j];
        if (widget.type !== "org.kde.plasma.icontasks" &&
            widget.type !== "org.kde.plasma.taskmanager") {
            continue;
        }
        widget.currentConfigGroup = ["General"];
        var launchers = widget.readConfig("launchers", []);
        if (typeof launchers === "string") {
            launchers = launchers ? launchers.split(",") : [];
        }
        var changed = false;
        for (var k = 0; k < launchers.length; k++) {
            if (launchers[k] === "applications:firefox.desktop" ||
                launchers[k] === "applications:org.mozilla.firefox.desktop") {
                launchers[k] = "applications:one.ablaze.floorp.desktop";
                changed = true;
            }
        }
        if (changed) {
            widget.writeConfig("launchers", launchers);
            widget.reloadConfig();
        }
    }
}
