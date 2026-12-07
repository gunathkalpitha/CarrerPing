class RobotsPolicy {
  RobotsPolicy(this.body);
  final String body;
  bool allows(Uri uri) {
    final groups = <({List<String> agents, List<(bool, String)> rules})>[];
    var agents = <String>[], rules = <(bool, String)>[];
    void finish() {
      if (agents.isNotEmpty) groups.add((agents: agents, rules: rules));
      agents = [];
      rules = [];
    }

    for (final raw in body.split('\n')) {
      final line = raw.split('#').first.trim();
      final split = line.indexOf(':');
      if (split < 0) continue;
      final key = line.substring(0, split).toLowerCase().trim();
      final value = line.substring(split + 1).trim();
      if (key == 'user-agent') {
        if (rules.isNotEmpty) finish();
        agents.add(value.toLowerCase());
      } else if (key == 'allow' || key == 'disallow') {
        if (value.isNotEmpty) rules.add((key == 'allow', value));
      }
    }
    finish();
    final specific = groups
        .where((g) => g.agents.any((a) => a != '*' && 'careerping'.contains(a)))
        .toList();
    final chosen = specific.isNotEmpty
        ? specific
        : groups.where((g) => g.agents.contains('*'));
    var longest = -1, allowed = true;
    final path = uri.hasQuery ? '${uri.path}?${uri.query}' : uri.path;
    for (final group in chosen) {
      for (final (allow, pattern) in group.rules) {
        final end = pattern.endsWith(r'$');
        final rawPattern = end
            ? pattern.substring(0, pattern.length - 1)
            : pattern;
        final re =
            '^${rawPattern.split('*').map(RegExp.escape).join('.*')}${end ? r'$' : ''}';
        if (RegExp(re).hasMatch(path) &&
            (pattern.length > longest || pattern.length == longest && allow)) {
          longest = pattern.length;
          allowed = allow;
        }
      }
    }
    return allowed;
  }
}
