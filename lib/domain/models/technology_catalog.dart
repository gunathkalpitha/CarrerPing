class TechnologyGroup {
  const TechnologyGroup(this.id, this.label, this.terms);
  final String id, label;
  final List<String> terms;
}

const technologyCatalog = [
  TechnologyGroup('flutter', 'Flutter / Dart', ['flutter', 'dart']),
  TechnologyGroup('react', 'React', ['react', 'reactjs', 'react.js']),
  TechnologyGroup('react-native', 'React Native', [
    'react native',
    'react-native',
  ]),
  TechnologyGroup('typescript', 'TypeScript', ['typescript', 'type script']),
  TechnologyGroup('nextjs', 'Next.js', ['next.js', 'nextjs', 'next js']),
  TechnologyGroup('javascript', 'JavaScript', ['javascript', 'java script']),
  TechnologyGroup('nodejs', 'Node.js', ['node.js', 'nodejs', 'node js']),
  TechnologyGroup('dotnet', 'C# / .NET', ['c#', '.net', 'dotnet', 'asp.net']),
  TechnologyGroup('java', 'Java / Spring', ['java', 'spring', 'spring boot']),
  TechnologyGroup('python', 'Python', ['python', 'django', 'fastapi']),
  TechnologyGroup('php', 'PHP / Laravel', ['php', 'laravel']),
  TechnologyGroup('sql', 'SQL / databases', [
    'sql',
    'mysql',
    'postgresql',
    'postgres',
    'sql server',
  ]),
  TechnologyGroup('aws', 'AWS', ['aws', 'amazon web services']),
  TechnologyGroup('docker', 'Docker', ['docker', 'containerization']),
  TechnologyGroup('kubernetes', 'Kubernetes', ['kubernetes', 'k8s']),
  TechnologyGroup('qa', 'Quality assurance', [
    'quality assurance',
    'qa',
    'software testing',
    'selenium',
  ]),
  TechnologyGroup('mobile-stack', 'Mobile development', [
    'mobile',
    'flutter',
    'dart',
    'react native',
    'android',
    'kotlin',
    'swift',
  ]),
  TechnologyGroup('frontend-stack', 'Frontend web', [
    'frontend',
    'front end',
    'react',
    'typescript',
    'next.js',
    'nextjs',
    'angular',
    'vue',
  ]),
  TechnologyGroup('backend-stack', 'Backend development', [
    'backend',
    'back end',
    'c#',
    '.net',
    'node.js',
    'nodejs',
    'spring',
    'django',
    'rest api',
  ]),
  TechnologyGroup('cloud-stack', 'Cloud & DevOps', [
    'cloud',
    'docker',
    'aws',
    'azure',
    'linux',
    'kubernetes',
    'devops',
  ]),
  TechnologyGroup('security-stack', 'Cybersecurity', [
    'cyber security',
    'cybersecurity',
    'network security',
    'soc analyst',
    'penetration testing',
  ]),
];

TechnologyGroup? technologyGroup(String id) =>
    technologyCatalog.where((g) => g.id == id).firstOrNull;
String technologyLabel(String id) => technologyGroup(id)?.label ?? id;
List<String> technologyTerms(String id, Map<String, List<String>> aliases) =>
    aliases[id] ?? technologyGroup(id)?.terms ?? [id];
