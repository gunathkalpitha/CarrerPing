enum MatchMode { any, all }

class AppSettings {
  const AppSettings({
    this.include = const ['software engineer', 'flutter', 'react', 'intern'],
    this.exclude = const ['senior', 'sales', 'teacher'],
    this.categories = const ['it-jobs'],
    this.technologies = const [],
    this.categoryMode = MatchMode.any,
    this.keywordMode = MatchMode.any,
    this.technologyMode = MatchMode.any,
    this.threshold = 3,
    this.interval = 15,
    this.quietEnabled = false,
    this.quietStart = 22 * 60,
    this.quietEnd = 6 * 60,
    this.onboarded = false,
    this.activeDays = const [1, 2, 3, 4, 5, 6, 7],
    this.activeHoursEnabled = false,
    this.activeStart = 8 * 60,
    this.activeEnd = 22 * 60,
    this.aliases = const {
      'react': ['react', 'reactjs', 'react.js'],
      'flutter': ['flutter', 'dart'],
      'intern': ['intern', 'internship', 'trainee'],
    },
  });
  final List<String> include, exclude, categories, technologies;
  final MatchMode categoryMode, keywordMode, technologyMode;
  final List<int> activeDays;
  final bool activeHoursEnabled;
  final int activeStart, activeEnd;
  final Map<String, List<String>> aliases;
  final int threshold, interval, quietStart, quietEnd;
  final bool quietEnabled, onboarded;

  Map<String, dynamic> toJson() => {
    'include': include,
    'exclude': exclude,
    'categories': categories,
    'technologies': technologies,
    'categoryMode': categoryMode.name,
    'keywordMode': keywordMode.name,
    'technologyMode': technologyMode.name,
    'activeDays': activeDays,
    'activeHoursEnabled': activeHoursEnabled,
    'activeStart': activeStart,
    'activeEnd': activeEnd,
    'threshold': threshold,
    'interval': interval,
    'quietEnabled': quietEnabled,
    'quietStart': quietStart,
    'quietEnd': quietEnd,
    'onboarded': onboarded,
    'aliases': aliases,
  };
  factory AppSettings.fromJson(Map<String, dynamic> json) => AppSettings(
    include: List<String>.from(json['include'] ?? const ['flutter']),
    exclude: List<String>.from(json['exclude'] ?? const []),
    categories: List<String>.from(json['categories'] ?? const ['it-jobs']),
    technologies: List<String>.from(json['technologies'] ?? const []),
    categoryMode: json['categoryMode'] == 'all' ? MatchMode.all : MatchMode.any,
    keywordMode: json['keywordMode'] == 'all' ? MatchMode.all : MatchMode.any,
    technologyMode: json['technologyMode'] == 'all'
        ? MatchMode.all
        : MatchMode.any,
    activeDays: List<int>.from(
      json['activeDays'] ?? const [1, 2, 3, 4, 5, 6, 7],
    ).where((d) => d >= 1 && d <= 7).toSet().toList(),
    activeHoursEnabled: json['activeHoursEnabled'] == true,
    activeStart: ((json['activeStart'] as num?)?.toInt() ?? 480).clamp(0, 1439),
    activeEnd: ((json['activeEnd'] as num?)?.toInt() ?? 1320).clamp(0, 1439),
    threshold: ((json['threshold'] as num?)?.toInt() ?? 3).clamp(1, 100),
    interval: ((json['interval'] as num?)?.toInt() ?? 15).clamp(15, 240),
    quietEnabled: json['quietEnabled'] == true,
    quietStart: ((json['quietStart'] as num?)?.toInt() ?? 1320).clamp(0, 1439),
    quietEnd: ((json['quietEnd'] as num?)?.toInt() ?? 360).clamp(0, 1439),
    onboarded: json['onboarded'] == true,
    aliases: json['aliases'] == null
        ? const {}
        : (json['aliases'] as Map<String, dynamic>).map(
            (k, v) => MapEntry(k, List<String>.from(v as List)),
          ),
  );
  AppSettings copyWith({
    List<String>? include,
    List<String>? exclude,
    List<String>? categories,
    List<String>? technologies,
    MatchMode? categoryMode,
    MatchMode? keywordMode,
    MatchMode? technologyMode,
    List<int>? activeDays,
    bool? activeHoursEnabled,
    int? activeStart,
    int? activeEnd,
    Map<String, List<String>>? aliases,
    int? threshold,
    int? interval,
    bool? quietEnabled,
    int? quietStart,
    int? quietEnd,
    bool? onboarded,
  }) => AppSettings(
    include: include ?? this.include,
    exclude: exclude ?? this.exclude,
    categories: categories ?? this.categories,
    technologies: technologies ?? this.technologies,
    categoryMode: categoryMode ?? this.categoryMode,
    keywordMode: keywordMode ?? this.keywordMode,
    technologyMode: technologyMode ?? this.technologyMode,
    activeDays: activeDays ?? this.activeDays,
    activeHoursEnabled: activeHoursEnabled ?? this.activeHoursEnabled,
    activeStart: activeStart ?? this.activeStart,
    activeEnd: activeEnd ?? this.activeEnd,
    aliases: aliases ?? this.aliases,
    threshold: threshold ?? this.threshold,
    interval: interval ?? this.interval,
    quietEnabled: quietEnabled ?? this.quietEnabled,
    quietStart: quietStart ?? this.quietStart,
    quietEnd: quietEnd ?? this.quietEnd,
    onboarded: onboarded ?? this.onboarded,
  );
}
