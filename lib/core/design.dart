import 'package:flutter/material.dart';

const careerIndigo = Color(0xff382477);
const careerCoral = Color(0xffd16a56);
const careerPaper = Color(0xfffaf8f5);

class CareerPingWordmark extends StatelessWidget {
  const CareerPingWordmark({
    super.key,
    this.size = 26,
    this.withIcon = true,
    this.onNotifications,
    this.unreadNotifications = 0,
  });
  final double size;
  final bool withIcon;
  final VoidCallback? onNotifications;
  final int unreadNotifications;
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      if (withIcon) ...[
        if (onNotifications != null)
          IconButton(
            key: const ValueKey('notification-bell'),
            tooltip: 'Notifications',
            onPressed: onNotifications,
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            padding: EdgeInsets.zero,
            icon: Semantics(
              label: '$unreadNotifications unread notifications',
              child: Badge(
                key: const ValueKey('notification-badge'),
                isLabelVisible: unreadNotifications > 0,
                backgroundColor: const Color(0xffc62828),
                textColor: Colors.white,
                label: Text(
                  unreadNotifications > 99 ? '99+' : '$unreadNotifications',
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                child: Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: careerIndigo,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.notifications_active_outlined,
                    color: Colors.white,
                    size: 20,
                  ),
                ),
              ),
            ),
          )
        else
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: careerIndigo,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.notifications_active_outlined,
              color: Colors.white,
              size: 20,
            ),
          ),
        SizedBox(width: onNotifications == null ? 10 : 4),
      ],
      Flexible(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text.rich(
            TextSpan(
              text: 'Career',
              children: [
                TextSpan(
                  text: 'Ping',
                  style: TextStyle(
                    color: Theme.of(context).brightness == Brightness.dark
                        ? const Color(0xffffb7a5)
                        : careerCoral,
                  ),
                ),
              ],
            ),
            style: TextStyle(
              fontFamily: 'Outfit',
              fontWeight: FontWeight.w700,
              fontSize: size,
              letterSpacing: -.8,
              color: Theme.of(context).colorScheme.onSurface,
            ),
            maxLines: 1,
          ),
        ),
      ),
    ],
  );
}

class PreferenceSection extends StatelessWidget {
  const PreferenceSection({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.child,
    this.trailing,
  });
  final String title, subtitle;
  final IconData icon;
  final Widget child;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primaryContainer
                      .withValues(alpha: .65),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  icon,
                  size: 19,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: Theme.of(context).textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.45,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              ?trailing,
            ],
          ),
          const SizedBox(height: 18),
          child,
        ],
      ),
    ),
  );
}

class SmallLabel extends StatelessWidget {
  const SmallLabel(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Text(
    text.toUpperCase(),
    style: TextStyle(
      fontSize: 10,
      fontWeight: FontWeight.w700,
      letterSpacing: 1.5,
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    ),
  );
}
