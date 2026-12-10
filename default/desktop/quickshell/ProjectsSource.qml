import QtQuick
import Quickshell.Io

// Projects (zanken project) as OmniMenu rows: Mod+P. Re-read each time the
// mode opens. Activating a row runs "zanken project open"; the save row
// turns the focused workspace into a project (named by the query, if any).
Item {
  id: projects

  required property bool active
  property var items: []
  property bool loaded: false
  property string error: ""

  function refresh() {
    projects.loaded = false;
    projects.error = "";
    probe.running = false;
    probe.running = true;
  }

  onActiveChanged: {
    if (active) refresh();
    else { probe.running = false; projects.items = []; }
  }

  // Appended after filtering so it is always offered; with a query it
  // saves under that name.
  function saveRow(query) {
    const name = (query || "").trim();
    return {
      title: name ? "Save this workspace as \"" + name + "\"" : "Save this workspace as a project",
      category: "New project",
      rawCategory: true,
      icon: "󰆓",
      exec: "",
      isProjectSave: true,
      projectName: name,
      _t: "", _k: "", _c: ""
    };
  }

  // "+ text" in the query: one row per project that appends the text to
  // its note, the focused project first.
  function noteRows(text) {
    const sorted = projects.items.slice().sort((a, b) => (b.category === "Here") - (a.category === "Here"));
    return sorted.map(p => ({
      title: "Add to " + p.projectName + " note: " + text,
      category: p.category === "Here" ? "This project" : "Note",
      rawCategory: true,
      icon: "󰏫",
      iconColor: p.iconColor,
      exec: "",
      isProjectNote: true,
      projectName: p.projectName,
      noteText: text,
      _t: "", _k: "", _c: ""
    }));
  }

  Process {
    id: probe
    command: ["zanken-project", "list", "--json"]
    stdout: StdioCollector {
      onStreamFinished: {
        if (!projects.active) return;
        try {
          const records = JSON.parse(this.text);
          records.sort((a, b) => (b.open - a.open) || a.name.localeCompare(b.name));
          projects.items = records.map(function(r) {
            const status = r.focused ? "Here" : r.open ? "Open: go to workspace" : "Closed: open it";
            return {
              title: r.name,
              category: status,
              rawCategory: true,
              icon: r.open ? "●" : "○",
              iconColor: r.accent || "",
              exec: "",
              isProject: true,
              projectName: r.name,
              projectDir: r.dir,
              projectSession: r.zellij + " (" + (r.session === "none" ? "new" : r.session) + ")",
              projectNote: r.note_text || "",
              _t: r.name.toLowerCase(),
              _k: "project workspace " + r.zellij.toLowerCase() + " " + (r.dir || "").toLowerCase(),
              _c: status.toLowerCase()
            };
          });
        } catch (e) {
          projects.items = [];
          projects.error = "COULD NOT LOAD PROJECTS";
        }
        projects.loaded = true;
      }
    }
    onExited: function(code, status) {
      if (projects.active && (code !== 0 || status !== 0)) {
        projects.error = "COULD NOT LOAD PROJECTS";
        projects.loaded = true;
      }
    }
  }
}
