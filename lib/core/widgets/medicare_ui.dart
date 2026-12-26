import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../app/theme/app_theme.dart';

class MediCareSectionHeading extends StatelessWidget {
  final String title;
  final Widget? trailing;

  const MediCareSectionHeading(
    this.title, {
    super.key,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, right: 4, bottom: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title.toUpperCase(),
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.75,
                ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

class MediCareGroupedSection extends StatelessWidget {
  final List<Widget> children;

  const MediCareGroupedSection({
    super.key,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppTheme.darkSurface : AppTheme.cardWhite;
    final dividerColor = isDark ? AppTheme.darkBorder : AppTheme.borderLight;

    final items = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      items.add(children[i]);
      if (i < children.length - 1) {
        items.add(Divider(height: 1, thickness: 1, indent: 52, color: dividerColor));
      }
    }

    return Container(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(18),
        boxShadow: isDark ? null : AppTheme.softShadow,
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: items,
      ),
    );
  }
}

class MediCareProfileHeader extends StatelessWidget {
  final String displayName;
  final String email;
  final String? photoUrl;
  final bool isEmailVerified;
  final bool showVerificationBadge;
  final VoidCallback onEdit;
  final VoidCallback? onVerifyTap;

  const MediCareProfileHeader({
    super.key,
    required this.displayName,
    required this.email,
    required this.onEdit,
    this.photoUrl,
    this.isEmailVerified = false,
    this.showVerificationBadge = false,
    this.onVerifyTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = isDark ? AppTheme.primaryTealDark : AppTheme.primaryTeal;
    final initial =
        displayName.isNotEmpty ? displayName.characters.first.toUpperCase() : 'M';

    return Row(
      children: [
        CircleAvatar(
          radius: 30,
          backgroundColor: accent.withValues(alpha: 0.14),
          backgroundImage: (photoUrl != null && photoUrl!.isNotEmpty)
              ? NetworkImage(photoUrl!)
              : null,
          child: (photoUrl == null || photoUrl!.isEmpty)
              ? Text(
                  initial,
                  style: TextStyle(
                    color: accent,
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                  ),
                )
              : null,
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Text(
                      displayName,
                      style: Theme.of(context).textTheme.titleLarge,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (showVerificationBadge) ...[
                    const SizedBox(width: 6),
                    InkWell(
                      onTap: isEmailVerified ? null : onVerifyTap,
                      borderRadius: BorderRadius.circular(10),
                      child: Tooltip(
                        message: isEmailVerified
                            ? 'Verified account'
                            : 'Tap to verify email',
                        child: Icon(
                          isEmailVerified
                              ? Icons.verified_rounded
                              : Icons.error_outline_rounded,
                          size: 17,
                          color: isEmailVerified
                              ? AppTheme.successGreen
                              : AppTheme.warningAmber,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              if (email.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  email,
                  style: Theme.of(context).textTheme.bodyMedium,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ],
          ),
        ),
        const SizedBox(width: 8),
        TextButton(
          onPressed: () {
            HapticFeedback.selectionClick();
            onEdit();
          },
          style: TextButton.styleFrom(
            foregroundColor: accent,
            backgroundColor: accent.withValues(alpha: 0.1),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
          ),
          child: const Text(
            'Edit',
            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
          ),
        ),
      ],
    );
  }
}

class MediCareCompactRow extends StatelessWidget {
  final IconData icon;
  final Color? iconColor;
  final String title;
  final String? value;
  final Color? titleColor;
  final VoidCallback onTap;
  final bool showChevron;

  const MediCareCompactRow({
    super.key,
    required this.icon,
    required this.title,
    required this.onTap,
    this.iconColor,
    this.value,
    this.titleColor,
    this.showChevron = true,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final defaultAccent =
        isDark ? AppTheme.primaryTealDark : AppTheme.primaryTeal;

    return InkWell(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Icon(icon, size: 21, color: iconColor ?? defaultAccent),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w500,
                  color: titleColor,
                ),
              ),
            ),
            if (value != null && value!.isNotEmpty) ...[
              Flexible(
                child: Text(
                  value!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontSize: 13.5,
                      ),
                ),
              ),
              const SizedBox(width: 4),
            ],
            if (showChevron)
              Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
          ],
        ),
      ),
    );
  }
}

class MediCareToggleRow extends StatelessWidget {
  final IconData icon;
  final Color? iconColor;
  final String title;
  final bool value;
  final ValueChanged<bool> onChanged;

  const MediCareToggleRow({
    super.key,
    required this.icon,
    required this.title,
    required this.value,
    required this.onChanged,
    this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final defaultAccent =
        isDark ? AppTheme.primaryTealDark : AppTheme.primaryTeal;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Row(
        children: [
          Icon(icon, size: 21, color: iconColor ?? defaultAccent),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          Switch.adaptive(
            value: value,
            activeTrackColor: defaultAccent,
            onChanged: (next) {
              HapticFeedback.selectionClick();
              onChanged(next);
            },
          ),
        ],
      ),
    );
  }
}

Future<T?> showMediCareSelectionSheet<T>({
  required BuildContext context,
  required String title,
  required List<({T value, String label})> options,
  required T currentValue,
}) {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final accent = isDark ? AppTheme.primaryTealDark : AppTheme.primaryTeal;

  return showModalBottomSheet<T>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 10),
            child: Text(title, style: Theme.of(ctx).textTheme.titleLarge),
          ),
          for (final opt in options)
            ListTile(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              title: Text(
                opt.label,
                style: TextStyle(
                  fontWeight: opt.value == currentValue
                      ? FontWeight.w700
                      : FontWeight.w500,
                ),
              ),
              trailing: opt.value == currentValue
                  ? Icon(Icons.check_rounded, color: accent)
                  : null,
              onTap: () {
                HapticFeedback.selectionClick();
                Navigator.pop(ctx, opt.value);
              },
            ),
        ],
      ),
    ),
  );
}

Future<bool> showMediCareConfirmDialog({
  required BuildContext context,
  required String title,
  required String message,
  required String confirmLabel,
  bool destructive = false,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: destructive
              ? FilledButton.styleFrom(
                  backgroundColor: AppTheme.dangerRed,
                  foregroundColor: Colors.white,
                )
              : null,
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return result == true;
}

class MediCareSkeletonList extends StatefulWidget {
  final int count;
  final double itemHeight;

  const MediCareSkeletonList({
    super.key,
    this.count = 4,
    this.itemHeight = 76,
  });

  @override
  State<MediCareSkeletonList> createState() => _MediCareSkeletonListState();
}

class _MediCareSkeletonListState extends State<MediCareSkeletonList>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final baseColor = isDark ? AppTheme.darkSurface : Colors.white;
    final pulseColor =
        isDark ? AppTheme.darkBorder : const Color(0xFFEAF0F4);

    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, _) {
        final color = Color.lerp(baseColor, pulseColor, _ctrl.value)!;
        return Column(
          children: [
            for (var i = 0; i < widget.count; i++) ...[
              Container(
                height: widget.itemHeight,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
              if (i < widget.count - 1) const SizedBox(height: 10),
            ],
          ],
        );
      },
    );
  }
}

class MediCareEmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Widget? action;

  const MediCareEmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = isDark ? AppTheme.primaryTealDark : AppTheme.primaryTeal;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 58,
              height: 58,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 30, color: accent),
            ),
            const SizedBox(height: 12),
            Text(
              title,
              style: Theme.of(context).textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              style: Theme.of(context).textTheme.bodyMedium,
              textAlign: TextAlign.center,
            ),
            if (action != null) ...[
              const SizedBox(height: 16),
              action!,
            ],
          ],
        ),
      ),
    );
  }
}

class MediCareErrorState extends StatelessWidget {
  final String message;
  final VoidCallback? onRetry;

  const MediCareErrorState({
    super.key,
    required this.message,
    this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline_rounded,
                size: 40, color: AppTheme.dangerRed),
            const SizedBox(height: 10),
            Text(
              message,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            if (onRetry != null) ...[
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Retry'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

void showMediCareSuccessSnackBar(BuildContext context, String message) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      content: Row(
        children: [
          const Icon(Icons.check_circle_rounded,
              color: AppTheme.primaryTealDark, size: 20),
          const SizedBox(width: 10),
          Expanded(child: Text(message)),
        ],
      ),
    ),
  );
}
