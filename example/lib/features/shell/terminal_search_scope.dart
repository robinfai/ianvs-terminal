enum TerminalSearchScope {
  activePane,
  currentTab,
  allTabs;

  String get label {
    return switch (this) {
      TerminalSearchScope.activePane => 'Active pane',
      TerminalSearchScope.currentTab => 'Current tab',
      TerminalSearchScope.allTabs => 'All tabs',
    };
  }

  String get shortLabel {
    return switch (this) {
      TerminalSearchScope.activePane => 'Pane',
      TerminalSearchScope.currentTab => 'Tab',
      TerminalSearchScope.allTabs => 'All',
    };
  }

  String get wireName {
    return switch (this) {
      TerminalSearchScope.activePane => 'active_pane',
      TerminalSearchScope.currentTab => 'current_tab',
      TerminalSearchScope.allTabs => 'all_tabs',
    };
  }
}
