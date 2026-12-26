import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import '../../../app/providers/app_providers.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/widgets/medicare_ui.dart';
import '../domain/support_ticket.dart';

class SupportFormScreen extends ConsumerStatefulWidget {
  final String? initialCategory;

  const SupportFormScreen({super.key, this.initialCategory});

  @override
  ConsumerState<SupportFormScreen> createState() => _SupportFormScreenState();
}

class _SupportFormScreenState extends ConsumerState<SupportFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _subjectCtrl = TextEditingController();
  final _descCtrl = TextEditingController();

  late String _category;
  Uint8List? _screenshotBytes;
  String? _screenshotBase64;
  bool _submitting = false;
  bool _seeded = false;

  @override
  void initState() {
    super.initState();
    _category = (widget.initialCategory != null &&
            SupportCategories.all.contains(widget.initialCategory))
        ? widget.initialCategory!
        : SupportCategories.reportProblem;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_seeded) {
      _seeded = true;
      final profile = ref.read(userProfileProvider).value;
      final user = ref.read(authStateProvider).value;
      if (profile != null && profile.displayName.isNotEmpty) {
        _nameCtrl.text = profile.displayName;
      } else if (user?.displayName != null && user!.displayName!.isNotEmpty) {
        _nameCtrl.text = user.displayName!;
      }
      if (user?.email != null && user!.email!.isNotEmpty) {
        _emailCtrl.text = user.email!;
      } else if (profile != null && profile.email.isNotEmpty) {
        _emailCtrl.text = profile.email;
      }
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _subjectCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickScreenshot() async {
    try {
      final picker = ImagePicker();
      final file = await picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1024,
        imageQuality: 65,
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (bytes.length > 320000) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Screenshot is too large. Please choose an image under 300 KB.',
            ),
          ),
        );
        return;
      }
      setState(() {
        _screenshotBytes = bytes;
        _screenshotBase64 = base64Encode(bytes);
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not attach screenshot: $e')),
      );
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _submitting = true);

    try {
      final result = await ref.read(supportRepositoryProvider).submitTicket(
            customerName: _nameCtrl.text.trim(),
            customerEmail: _emailCtrl.text.trim(),
            category: _category,
            subject: _subjectCtrl.text.trim(),
            description: _descCtrl.text.trim(),
            screenshotBase64: _screenshotBase64,
            source: 'android_app',
          );

      if (!mounted) return;
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          title: Row(
            children: [
              Icon(
                result.emailDelivered
                    ? Icons.check_circle_rounded
                    : Icons.warning_amber_rounded,
                color: result.emailDelivered
                    ? AppTheme.successGreen
                    : AppTheme.warningAmber,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  result.emailDelivered
                      ? 'Support Request Sent'
                      : 'Ticket Saved (Email Pending)',
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Your Support Ticket ID:',
                style: Theme.of(ctx).textTheme.bodySmall,
              ),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: AppTheme.primaryTeal.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: SelectableText(
                        result.ticket.ticketId,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          color: AppTheme.primaryTeal,
                          letterSpacing: 0.4,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.copy_rounded, size: 18),
                      onPressed: () {
                        Clipboard.setData(
                          ClipboardData(text: result.ticket.ticketId),
                        );
                        showMediCareSuccessSnackBar(
                          ctx,
                          'Ticket ID copied',
                        );
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              if (result.emailDelivered) ...[
                Text(
                  'Your request was delivered to ${AppConstants.supportEmail}.',
                ),
                const SizedBox(height: 6),
                Text(
                  result.ackEmailDelivered
                      ? 'An automatic acknowledgement email has been sent to ${_emailCtrl.text.trim()}.'
                      : 'Support email delivered, though the automatic acknowledgement could not be sent: ${result.errorMessage ?? ''}',
                  style: Theme.of(ctx).textTheme.bodySmall,
                ),
              ] else ...[
                Text(
                  'Your ticket was saved in MediCare, but email delivery to ${AppConstants.supportEmail} failed:',
                  style: TextStyle(color: Theme.of(ctx).colorScheme.error),
                ),
                const SizedBox(height: 6),
                Text(
                  result.errorMessage ?? 'Unknown email error.',
                  style: Theme.of(ctx).textTheme.bodySmall,
                ),
              ],
            ],
          ),
          actions: [
            FilledButton(
              onPressed: () {
                Navigator.pop(ctx);
                context.pop();
              },
              child: const Text('Done'),
            ),
          ],
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to submit support request: $e')),
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Contact Customer Care')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Direct support: ${AppConstants.supportEmail}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: AppTheme.primaryTeal,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _nameCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Your Name *',
                        prefixIcon: Icon(Icons.person_outline_rounded),
                      ),
                      textInputAction: TextInputAction.next,
                      validator: (v) =>
                          (v == null || v.trim().isEmpty) ? 'Required' : null,
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _emailCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Your Email *',
                        prefixIcon: Icon(Icons.email_outlined),
                      ),
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      validator: (v) {
                        final val = (v ?? '').trim();
                        if (val.isEmpty || !val.contains('@')) {
                          return 'Enter a valid email address';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 14),
                    DropdownButtonFormField<String>(
                      initialValue: _category,
                      decoration: const InputDecoration(
                        labelText: 'Issue Category *',
                        prefixIcon: Icon(Icons.category_outlined),
                      ),
                      items: SupportCategories.all
                          .map(
                            (c) => DropdownMenuItem(value: c, child: Text(c)),
                          )
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setState(() => _category = v);
                      },
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _subjectCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Subject *',
                        prefixIcon: Icon(Icons.title_rounded),
                      ),
                      textInputAction: TextInputAction.next,
                      validator: (v) => (v == null || v.trim().length < 2)
                          ? 'Please enter a short subject'
                          : null,
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _descCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Description *',
                        alignLabelWithHint: true,
                        hintText:
                            'Describe what happened (avoid sharing sensitive medical records)...',
                      ),
                      maxLines: 5,
                      validator: (v) => (v == null || v.trim().length < 5)
                          ? 'Please describe your issue (at least 5 characters)'
                          : null,
                    ),
                    const SizedBox(height: 16),
                    OutlinedButton.icon(
                      onPressed: _submitting ? null : _pickScreenshot,
                      icon: const Icon(Icons.attach_file_rounded),
                      label: Text(
                        _screenshotBytes == null
                            ? 'Attach Screenshot (Optional)'
                            : 'Change Screenshot',
                      ),
                    ),
                    if (_screenshotBytes != null) ...[
                      const SizedBox(height: 10),
                      Stack(
                        alignment: Alignment.topRight,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: Image.memory(
                              _screenshotBytes!,
                              height: 160,
                              width: double.infinity,
                              fit: BoxFit.cover,
                            ),
                          ),
                          IconButton.filledTonal(
                            icon: const Icon(Icons.close_rounded),
                            onPressed: () => setState(() {
                              _screenshotBytes = null;
                              _screenshotBase64 = null;
                            }),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 14),
                    Text(
                      'Privacy Notice: Please do not include sensitive medical prescriptions or diagnoses. Support requests are used only to resolve your technical or account issue.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      height: 50,
                      child: FilledButton(
                        onPressed: _submitting ? null : _submit,
                        child: _submitting
                            ? const SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.5,
                                  color: Colors.white,
                                ),
                              )
                            : const Text('Submit Support Request'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
