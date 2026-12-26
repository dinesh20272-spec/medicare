import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../app/theme/app_theme.dart';
import '../domain/scanned_medicine_data.dart';
import 'ocr_debug_screen.dart';

class MedicineVerificationScreen extends StatefulWidget {
  final ScannedMedicineData scanData;

  const MedicineVerificationScreen({
    super.key,
    required this.scanData,
  });

  @override
  State<MedicineVerificationScreen> createState() =>
      _MedicineVerificationScreenState();
}

class _MedicineVerificationScreenState
    extends State<MedicineVerificationScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _brandCtrl;
  late final TextEditingController _genericCtrl;
  late final TextEditingController _strengthCtrl;
  late final TextEditingController _formCtrl;
  late final TextEditingController _mfgCtrl;
  late final TextEditingController _expiryCtrl;
  late final TextEditingController _batchCtrl;

  bool _editMode = false;
  bool _confirmedAccuracy = false;

  @override
  void initState() {
    super.initState();
    final d = widget.scanData;
    _brandCtrl = TextEditingController(text: d.brandName ?? '');
    _genericCtrl = TextEditingController(text: d.genericName ?? '');
    _strengthCtrl = TextEditingController(text: d.strength ?? '');
    _formCtrl = TextEditingController(text: d.dosageForm ?? '');
    _mfgCtrl = TextEditingController(text: d.manufacturer ?? '');
    _expiryCtrl = TextEditingController(text: d.expiryDate ?? '');
    _batchCtrl = TextEditingController(text: d.batchNumber ?? '');
    if (!d.hasConfidentBrandName) {
      _editMode = true;
    }
  }

  @override
  void dispose() {
    _brandCtrl.dispose();
    _genericCtrl.dispose();
    _strengthCtrl.dispose();
    _formCtrl.dispose();
    _mfgCtrl.dispose();
    _expiryCtrl.dispose();
    _batchCtrl.dispose();
    super.dispose();
  }

  void _confirmAndContinue() {
    if (!_formKey.currentState!.validate()) return;
    if (!_confirmedAccuracy) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Please check the confirmation box verifying all details against your packaging or prescription.',
          ),
        ),
      );
      return;
    }

    final result = widget.scanData.copyWith(
      brandName: _brandCtrl.text.trim(),
      genericName:
          _genericCtrl.text.trim().isEmpty ? null : _genericCtrl.text.trim(),
      strength:
          _strengthCtrl.text.trim().isEmpty ? null : _strengthCtrl.text.trim(),
      dosageForm: _formCtrl.text.trim().isEmpty ? null : _formCtrl.text.trim(),
      manufacturer: _mfgCtrl.text.trim().isEmpty ? null : _mfgCtrl.text.trim(),
      expiryDate:
          _expiryCtrl.text.trim().isEmpty ? null : _expiryCtrl.text.trim(),
      batchNumber:
          _batchCtrl.text.trim().isEmpty ? null : _batchCtrl.text.trim(),
      isUserVerified: true,
    );
    context.pop(result);
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.scanData;
    final hasMultiple = d.possibleBrandNames.length > 1;
    final unclearName = !d.hasConfidentBrandName && !hasMultiple;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Scan Results'),
        actions: [
          IconButton(
            tooltip: 'OCR Debug Info',
            icon: const Icon(Icons.bug_report_outlined),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => OcrDebugScreen(scanData: d),
                ),
              );
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 36),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Scan status header banner
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: d.hasReadableText
                          ? AppTheme.successGreen.withValues(alpha: 0.1)
                          : AppTheme.warningAmber.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: (d.hasReadableText
                                ? AppTheme.successGreen
                                : AppTheme.warningAmber)
                            .withValues(alpha: 0.35),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          d.hasReadableText
                              ? Icons.check_circle_rounded
                              : Icons.info_outline_rounded,
                          color: d.hasReadableText
                              ? AppTheme.successGreen
                              : AppTheme.warningAmber,
                          size: 28,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                d.hasReadableText
                                    ? 'Scan complete — verify details'
                                    : 'Limited text detected',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15,
                                ),
                              ),
                              const SizedBox(height: 2),
                              const Text(
                                'Always compare extracted text against the original package or prescription.',
                                style: TextStyle(fontSize: 12.5),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  if (d.imageBytes != null) ...[
                    ClipRRect(
                      borderRadius: BorderRadius.circular(18),
                      child: Container(
                        color: Colors.black12,
                        child: Image.memory(
                          d.imageBytes!,
                          height: 180,
                          width: double.infinity,
                          fit: BoxFit.contain,
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],
                  if (unclearName && d.allReadableLines.isNotEmpty) ...[
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Tap the medicine name from the detected lines, or type it below:',
                              style: TextStyle(fontWeight: FontWeight.w600),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: d.allReadableLines.take(12).map((line) {
                                return ActionChip(
                                  label: Text(line),
                                  onPressed: () {
                                    setState(() {
                                      _brandCtrl.text = line;
                                      _editMode = true;
                                    });
                                  },
                                );
                              }).toList(),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (hasMultiple) ...[
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Multiple possible brand names found — select the correct one:',
                              style: TextStyle(fontWeight: FontWeight.w600),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: d.possibleBrandNames.map((name) {
                                return ActionChip(
                                  label: Text(name),
                                  onPressed: () {
                                    setState(() {
                                      _brandCtrl.text = name;
                                      _editMode = true;
                                    });
                                  },
                                );
                              }).toList(),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (d.isExpired) ...[
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppTheme.dangerRed.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(
                        'Warning: Expiry date (${d.expiryDate}) appears to be in the past. Please inspect the physical package.',
                        style: const TextStyle(
                          color: AppTheme.dangerRed,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  // Extracted fields card
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _VerifiedField(
                            label: 'Brand Name *',
                            controller: _brandCtrl,
                            originalExtracted: d.brandName,
                            isUncertain: d.uncertainFields.contains('brandName'),
                            readOnly: !_editMode,
                            requiredField: true,
                            onChanged: (_) => setState(() {}),
                          ),
                          const SizedBox(height: 12),
                          _VerifiedField(
                            label: 'Generic Name',
                            controller: _genericCtrl,
                            originalExtracted: d.genericName,
                            isUncertain:
                                d.uncertainFields.contains('genericName'),
                            readOnly: !_editMode,
                            onChanged: (_) => setState(() {}),
                          ),
                          const SizedBox(height: 12),
                          _VerifiedField(
                            label: 'Strength',
                            controller: _strengthCtrl,
                            originalExtracted: d.strength,
                            isUncertain: d.uncertainFields.contains('strength'),
                            readOnly: !_editMode,
                            onChanged: (_) => setState(() {}),
                          ),
                          const SizedBox(height: 12),
                          _VerifiedField(
                            label: 'Dosage Form',
                            controller: _formCtrl,
                            originalExtracted: d.dosageForm,
                            isUncertain:
                                d.uncertainFields.contains('dosageForm'),
                            readOnly: !_editMode,
                            onChanged: (_) => setState(() {}),
                          ),
                          const SizedBox(height: 12),
                          _VerifiedField(
                            label: 'Manufacturer',
                            controller: _mfgCtrl,
                            originalExtracted: d.manufacturer,
                            isUncertain:
                                d.uncertainFields.contains('manufacturer'),
                            readOnly: !_editMode,
                            onChanged: (_) => setState(() {}),
                          ),
                          const SizedBox(height: 12),
                          _VerifiedField(
                            label: 'Expiry Date',
                            controller: _expiryCtrl,
                            originalExtracted: d.expiryDate,
                            isUncertain:
                                d.uncertainFields.contains('expiryDate'),
                            readOnly: !_editMode,
                            onChanged: (_) => setState(() {}),
                          ),
                          const SizedBox(height: 12),
                          _VerifiedField(
                            label: 'Batch Number',
                            controller: _batchCtrl,
                            originalExtracted: d.batchNumber,
                            isUncertain:
                                d.uncertainFields.contains('batchNumber'),
                            readOnly: !_editMode,
                            onChanged: (_) => setState(() {}),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (d.rawOcrText.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Card(
                      child: ExpansionTile(
                        title: const Text('Raw Detected Label Text'),
                        children: [
                          Padding(
                            padding: const EdgeInsets.all(14),
                            child: SelectableText(d.rawOcrText),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  CheckboxListTile(
                    value: _confirmedAccuracy,
                    onChanged: (v) =>
                        setState(() => _confirmedAccuracy = v ?? false),
                    controlAffinity: ListTileControlAffinity.leading,
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      'I verified these details against the physical package or prescription.',
                      style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
                    ),
                  ),
                  const SizedBox(height: 14),
                  // Confirm / Edit / Retake
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: AppTheme.brandGradient,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: FilledButton.icon(
                      onPressed: _confirmAndContinue,
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.transparent,
                        shadowColor: Colors.transparent,
                      ),
                      icon: const Icon(Icons.check_circle_outline_rounded),
                      label: const Text('Confirm & Continue'),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () =>
                              setState(() => _editMode = !_editMode),
                          icon: Icon(_editMode
                              ? Icons.visibility_outlined
                              : Icons.edit_outlined),
                          label: Text(_editMode ? 'Lock' : 'Edit'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => context.pop(),
                          icon: const Icon(Icons.refresh_rounded),
                          label: const Text('Retake'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _VerifiedField extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final String? originalExtracted;
  final bool isUncertain;
  final bool readOnly;
  final bool requiredField;
  final ValueChanged<String> onChanged;

  const _VerifiedField({
    required this.label,
    required this.controller,
    required this.originalExtracted,
    required this.readOnly,
    required this.onChanged,
    this.isUncertain = false,
    this.requiredField = false,
  });

  @override
  Widget build(BuildContext context) {
    final current = controller.text.trim();
    final isNotDetected =
        (originalExtracted == null || originalExtracted!.trim().isEmpty) &&
            current.isEmpty;
    final isUserEdited =
        current.isNotEmpty && current != (originalExtracted ?? '');

    final String statusText;
    final Color statusColor;
    if (isNotDetected) {
      statusText = 'Not detected';
      statusColor = AppTheme.textSlate;
    } else if (isUserEdited) {
      statusText = 'Edited';
      statusColor = AppTheme.successGreen;
    } else if (isUncertain) {
      statusText = 'Needs verification';
      statusColor = AppTheme.warningAmber;
    } else {
      statusText = 'Extracted';
      statusColor = AppTheme.primaryTeal;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: statusColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                statusText,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: statusColor,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        TextFormField(
          controller: controller,
          readOnly: readOnly,
          onChanged: onChanged,
          decoration: InputDecoration(
            hintText: 'Not detected – enter manually',
            enabledBorder: isUncertain && !isUserEdited
                ? OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide:
                        const BorderSide(color: AppTheme.warningAmber, width: 2),
                  )
                : null,
          ),
          validator: requiredField
              ? (v) {
                  if (v == null || v.trim().isEmpty) {
                    return 'Medicine name is required';
                  }
                  return null;
                }
              : null,
        ),
      ],
    );
  }
}
