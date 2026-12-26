import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'package:uuid/uuid.dart';
import '../../../app/providers/app_providers.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/services/notification_service.dart';
import '../../../core/services/reminder_intelligence.dart';
import '../../../core/services/voice_service.dart';
import '../domain/medicine.dart';
import '../domain/scanned_medicine_data.dart';

class AddMedicineScreen extends ConsumerStatefulWidget {
  final Medicine? existingMedicine;
  final ScannedMedicineData? initialScan;

  const AddMedicineScreen({
    super.key,
    this.existingMedicine,
    this.initialScan,
  });

  @override
  ConsumerState<AddMedicineScreen> createState() => _AddMedicineScreenState();
}

class _AddMedicineScreenState extends ConsumerState<AddMedicineScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _genericCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _strengthCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  final _instructionsCtrl = TextEditingController();

  int _entryTab = 0; // 0=Manual, 1=Camera, 2=Voice
  String _entryMethod = 'manual';
  String _medicineType = 'Tablet';
  DateTime _startDate = DateTime.now();
  DateTime? _endDate;
  bool _isOngoing = true;
  List<String> _reminderTimes = ['08:00'];
  Map<String, String> _timeSlotLabels = {'08:00': 'Morning'};
  bool _alarmEnabled = false;
  String _repeatFrequency = 'daily';
  List<int> _selectedDays = [1, 2, 3, 4, 5, 6, 7];
  bool _saving = false;

  static const List<String> _medicineTypes = [
    'Tablet',
    'Capsule',
    'Syrup',
    'Injection',
    'Drops',
    'Inhaler',
    'Cream',
    'Other',
  ];

  // Verified scan state
  ScannedMedicineData? _verifiedScan;

  // Voice state
  bool _listening = false;
  String _recognizedSpeech = '';
  String? _voiceError;
  List<LocaleName> _locales = [];
  String? _selectedLocaleId;

  @override
  void initState() {
    super.initState();
    final med = widget.existingMedicine;
    if (med != null) {
      _nameCtrl.text = med.name;
      _descCtrl.text = med.description ?? '';
      _strengthCtrl.text = med.strength ?? '';
      _notesCtrl.text = med.notes ?? '';
      _instructionsCtrl.text = med.prescribedInstructions ?? '';
      _startDate = med.startDate;
      _endDate = med.endDate;
      _isOngoing = med.isOngoing;
      _reminderTimes = List<String>.from(med.reminderTimes);
      _timeSlotLabels = Map<String, String>.from(med.timeSlotLabels);
      _alarmEnabled = med.alarmEnabled;
      _repeatFrequency = med.repeatFrequency;
      _selectedDays = List<int>.from(med.selectedDays);
      _entryMethod = med.entryMethod;
    } else if (widget.initialScan != null) {
      _applyVerifiedScan(widget.initialScan!);
      _entryTab = 1;
    }
    _loadVoiceLocales();
  }

  void _applyVerifiedScan(ScannedMedicineData verified) {
    _verifiedScan = verified;
    _entryMethod = 'camera';
    _nameCtrl.text = verified.brandName ?? '';
    if (verified.genericName != null && verified.genericName!.isNotEmpty) {
      _genericCtrl.text = verified.genericName!;
    }
    if (verified.strength != null && verified.strength!.isNotEmpty) {
      _strengthCtrl.text = verified.strength!;
    }
    if (verified.dosageForm != null &&
        _medicineTypes.contains(verified.dosageForm)) {
      _medicineType = verified.dosageForm!;
    }
    final noteParts = [
      if (verified.manufacturer != null && verified.manufacturer!.isNotEmpty)
        'Mfg: ${verified.manufacturer}',
      if (verified.expiryDate != null && verified.expiryDate!.isNotEmpty)
        'Exp: ${verified.expiryDate}',
      if (verified.batchNumber != null && verified.batchNumber!.isNotEmpty)
        'Batch: ${verified.batchNumber}',
    ];
    if (noteParts.isNotEmpty) {
      _notesCtrl.text = noteParts.join(' | ');
    }
  }

  Future<void> _loadVoiceLocales() async {
    final locales = await VoiceService.instance.getLocales();
    if (mounted && locales.isNotEmpty) {
      setState(() {
        _locales = locales;
        _selectedLocaleId = locales.first.localeId;
      });
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _genericCtrl.dispose();
    _descCtrl.dispose();
    _strengthCtrl.dispose();
    _notesCtrl.dispose();
    _instructionsCtrl.dispose();
    VoiceService.instance.stopListening();
    super.dispose();
  }

  Future<void> _openScanner() async {
    final verified = await context.push<ScannedMedicineData>('/medicines/scan');
    if (verified == null || !mounted) return;
    setState(() {
      _verifiedScan = verified;
      _entryMethod = 'camera';
      _nameCtrl.text = verified.brandName ?? '';
      if (verified.strength != null && verified.strength!.isNotEmpty) {
        _strengthCtrl.text = verified.strength!;
      }
      final descParts = [
        if (verified.genericName != null && verified.genericName!.isNotEmpty)
          'Generic: ${verified.genericName}',
        if (verified.dosageForm != null && verified.dosageForm!.isNotEmpty)
          'Form: ${verified.dosageForm}',
      ];
      if (descParts.isNotEmpty) {
        _descCtrl.text = descParts.join(' • ');
      }
      final noteParts = [
        if (verified.manufacturer != null && verified.manufacturer!.isNotEmpty)
          'Mfg: ${verified.manufacturer}',
        if (verified.expiryDate != null && verified.expiryDate!.isNotEmpty)
          'Exp: ${verified.expiryDate}',
        if (verified.batchNumber != null && verified.batchNumber!.isNotEmpty)
          'Batch: ${verified.batchNumber}',
      ];
      if (noteParts.isNotEmpty) {
        _notesCtrl.text = noteParts.join(' | ');
      }
    });
  }

  Future<void> _toggleVoice() async {
    if (_listening) {
      await VoiceService.instance.stopListening();
      if (mounted) setState(() => _listening = false);
      return;
    }
    setState(() {
      _listening = true;
      _voiceError = null;
      _recognizedSpeech = '';
    });
    await VoiceService.instance.startListening(
      localeId: _selectedLocaleId,
      onResult: (text, isFinal) {
        if (!mounted) return;
        setState(() {
          _recognizedSpeech = text;
          _entryMethod = 'voice';
          if (isFinal) _listening = false;
        });
      },
      onError: (err) {
        if (!mounted) return;
        setState(() {
          _voiceError = err;
          _listening = false;
        });
      },
    );
  }

  Future<void> _addTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 9, minute: 0),
    );
    if (picked == null || !mounted) return;
    final formatted =
        '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
    final inferredSlot = TimeSlotHelper.slotForTime(formatted);

    final chosenSlot = await showDialog<String>(
      context: context,
      builder: (ctx) {
        var slot = inferredSlot;
        return StatefulBuilder(
          builder: (ctx, setDialogState) => AlertDialog(
            title: Text('Time Slot for ${TimeSlotHelper.format12Hour(formatted)}'),
            content: DropdownButtonFormField<String>(
              initialValue: slot,
              decoration: const InputDecoration(labelText: 'Time Slot'),
              items: TimeSlotHelper.standardSlots
                  .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                  .toList(),
              onChanged: (v) {
                if (v != null) setDialogState(() => slot = v);
              },
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, slot),
                child: const Text('Add'),
              ),
            ],
          ),
        );
      },
    );
    if (chosenSlot == null) return;

    setState(() {
      if (!_reminderTimes.contains(formatted)) {
        _reminderTimes.add(formatted);
        _reminderTimes.sort();
      }
      _timeSlotLabels[formatted] = chosenSlot;
    });
  }

  Future<void> _pickDate({required bool isStart}) async {
    final initial = isStart ? _startDate : (_endDate ?? _startDate);
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked == null) return;
    setState(() {
      if (isStart) {
        _startDate = picked;
      } else {
        _endDate = picked;
      }
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_reminderTimes.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please add at least one reminder time.')),
      );
      return;
    }

    if (_entryMethod == 'camera' && !(_verifiedScan?.isUserVerified ?? false)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Please scan and verify the medicine details before saving.',
          ),
        ),
      );
      return;
    }

    if (_entryMethod == 'camera' || _entryMethod == 'voice') {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Verify Medicine Name'),
          content: Text(
            'Please confirm that "${_nameCtrl.text.trim()}" matches your prescription or medicine label before saving.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Edit'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Confirm & Save'),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
    }

    final user = ref.read(authStateProvider).value;
    if (user == null) return;
    setState(() => _saving = true);

    try {
      final existing = widget.existingMedicine;
      final descParts = <String>[
        if (_genericCtrl.text.trim().isNotEmpty)
          'Generic: ${_genericCtrl.text.trim()}',
        'Type: $_medicineType',
        if (_descCtrl.text.trim().isNotEmpty) _descCtrl.text.trim(),
      ];
      final med = Medicine(
        id: existing?.id ?? const Uuid().v4(),
        ownerId: user.uid,
        name: _nameCtrl.text.trim(),
        description: descParts.join(' • '),
        strength:
            _strengthCtrl.text.trim().isEmpty ? null : _strengthCtrl.text.trim(),
        notes: _notesCtrl.text.trim().isEmpty ? null : _notesCtrl.text.trim(),
        prescribedInstructions: _instructionsCtrl.text.trim().isEmpty
            ? null
            : _instructionsCtrl.text.trim(),
        startDate: _startDate,
        endDate: _isOngoing ? null : _endDate,
        isOngoing: _isOngoing,
        reminderTimes: _reminderTimes,
        timeSlotLabels: _timeSlotLabels,
        alarmEnabled: _alarmEnabled,
        repeatFrequency: _repeatFrequency,
        selectedDays: _selectedDays,
        status: existing?.status ?? 'active',
        entryMethod: _entryMethod,
      );

      await ref.read(medicineRepositoryProvider).saveMedicine(
            user.uid,
            med,
            isNew: existing == null,
          );
      final profile = ref.read(userProfileProvider).value;
      if (_alarmEnabled && profile != null && !profile.optionalAlarmEnabled) {
        await ref.read(authRepositoryProvider).saveProfile(
              profile.copyWith(optionalAlarmEnabled: true),
            );
      }

      // Directly request permission (on Android) and reschedule notifications/alarms
      // immediately so scheduling never depends on DashboardScreen being mounted.
      var scheduledCount = 0;
      NotificationPermissionStatus? permStatus;
      if (!kIsWeb) {
        await NotificationService.instance.requestPermission();
        final currentMeds = List<Medicine>.from(
          ref.read(medicinesProvider).value ?? const [],
        );
        currentMeds.removeWhere((m) => m.id == med.id);
        currentMeds.add(med);
        final logs = ref.read(reminderLogsProvider).value ?? const [];
        scheduledCount = await NotificationService.instance.syncForProfile(
          medicines: currentMeds,
          logs: logs,
          profile: profile,
        );
        permStatus = await NotificationService.instance.checkPermissionStatus();
      }

      if (mounted) {
        final String msg;
        if (!kIsWeb && permStatus != null && !permStatus.notificationsGranted) {
          msg =
              'Medicine saved, but Android Notification permission is off. Enable it in Settings.';
        } else if (!kIsWeb &&
            permStatus != null &&
            !permStatus.exactAlarmsGranted) {
          msg =
              'Saved ($scheduledCount alerts queued). Allow "Alarms & reminders" for exact timing.';
        } else {
          msg = existing == null
              ? 'Medicine saved ($scheduledCount reminder alerts scheduled).'
              : 'Medicine schedule updated ($scheduledCount reminder alerts scheduled).';
        }
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(msg)),
        );
        context.pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to save medicine: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existingMedicine != null;

    return Scaffold(
      resizeToAvoidBottomInset: true,
      appBar: AppBar(
        title: Text(isEdit ? 'Edit Medicine' : 'Add Medicine'),
      ),
      body: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (!isEdit) ...[
                    SegmentedButton<int>(
                      segments: const [
                        ButtonSegment(
                          value: 0,
                          icon: Icon(Icons.edit_note_rounded),
                          label: Text('Manual'),
                        ),
                        ButtonSegment(
                          value: 1,
                          icon: Icon(Icons.camera_alt_outlined),
                          label: Text('Scan'),
                        ),
                        ButtonSegment(
                          value: 2,
                          icon: Icon(Icons.mic_none_rounded),
                          label: Text('Voice'),
                        ),
                      ],
                      selected: {_entryTab},
                      onSelectionChanged: (set) {
                        setState(() => _entryTab = set.first);
                      },
                    ),
                    const SizedBox(height: 16),
                    if (_entryTab == 1) _buildCameraSection(),
                    if (_entryTab == 2) _buildVoiceSection(),
                  ],
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'Medicine Details',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          const SizedBox(height: 14),
                          TextFormField(
                            controller: _nameCtrl,
                            textInputAction: TextInputAction.next,
                            textCapitalization: TextCapitalization.words,
                            decoration: const InputDecoration(
                              labelText: 'Medicine Name *',
                              hintText: 'Enter medicine name',
                              prefixIcon: Icon(Icons.medication_outlined),
                            ),
                            validator: (v) {
                              if (v == null || v.trim().isEmpty) {
                                return 'Please enter the medicine name';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _genericCtrl,
                            textInputAction: TextInputAction.next,
                            textCapitalization: TextCapitalization.words,
                            decoration: const InputDecoration(
                              labelText: 'Generic Name (optional)',
                              hintText: 'Enter active ingredient',
                              prefixIcon: Icon(Icons.biotech_outlined),
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _strengthCtrl,
                            textInputAction: TextInputAction.next,
                            decoration: const InputDecoration(
                              labelText: 'Strength (optional)',
                              hintText: 'e.g. 500 mg',
                              prefixIcon: Icon(Icons.science_outlined),
                            ),
                          ),
                          const SizedBox(height: 12),
                          DropdownButtonFormField<String>(
                            initialValue: _medicineType,
                            decoration: const InputDecoration(
                              labelText: 'Medicine Type',
                              prefixIcon: Icon(Icons.category_outlined),
                            ),
                            items: _medicineTypes
                                .map((type) => DropdownMenuItem(
                                      value: type,
                                      child: Text(type),
                                    ))
                                .toList(),
                            onChanged: (v) {
                              if (v != null) {
                                setState(() => _medicineType = v);
                              }
                            },
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _instructionsCtrl,
                            textInputAction: TextInputAction.next,
                            maxLines: 2,
                            decoration: const InputDecoration(
                              labelText: 'Instructions (optional)',
                              hintText:
                                  'Enter instructions from your doctor or label (e.g. After food)',
                              prefixIcon: Icon(Icons.assignment_outlined),
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _notesCtrl,
                            maxLines: 2,
                            decoration: const InputDecoration(
                              labelText: 'Notes (optional)',
                              prefixIcon: Icon(Icons.notes_rounded),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'Reminder Schedule',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Daily Time Slots (Morning / Afternoon / Evening / Night)',
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              for (final slot in const {
                                'Morning (8 AM)': ('08:00', 'Morning'),
                                'Afternoon (1 PM)': ('13:00', 'Afternoon'),
                                'Evening (6 PM)': ('18:00', 'Evening'),
                                'Night (8 PM)': ('20:00', 'Night'),
                              }.entries)
                                FilterChip(
                                  label: Text(slot.key),
                                  selected: _reminderTimes.contains(slot.value.$1),
                                  onSelected: (sel) {
                                    setState(() {
                                      final t = slot.value.$1;
                                      final lbl = slot.value.$2;
                                      if (sel) {
                                        if (!_reminderTimes.contains(t)) {
                                          _reminderTimes.add(t);
                                          _reminderTimes.sort();
                                        }
                                        _timeSlotLabels[t] = lbl;
                                      } else if (_reminderTimes.length > 1) {
                                        _reminderTimes.remove(t);
                                        _timeSlotLabels.remove(t);
                                      }
                                    });
                                  },
                                ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: () => _pickDate(isStart: true),
                                  icon: const Icon(Icons.calendar_today, size: 18),
                                  label: Text(
                                    'Start: ${DateFormat.MMMd().format(_startDate)}',
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              if (!_isOngoing)
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: () => _pickDate(isStart: false),
                                    icon: const Icon(Icons.event, size: 18),
                                    label: Text(
                                      _endDate == null
                                          ? 'End Date'
                                          : 'End: ${DateFormat.MMMd().format(_endDate!)}',
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          SwitchListTile.adaptive(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Ongoing schedule (no end date)'),
                            value: _isOngoing,
                            onChanged: (v) => setState(() => _isOngoing = v),
                          ),
                          SwitchListTile.adaptive(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Enable Alarm'),
                            subtitle: const Text(
                              'Optional alarm sound at scheduled time. Medicine notifications remain mandatory.',
                            ),
                            value: _alarmEnabled,
                            onChanged: (v) => setState(() => _alarmEnabled = v),
                          ),
                          const Divider(),
                          const SizedBox(height: 6),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Scheduled Doses',
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              TextButton.icon(
                                onPressed: _addTime,
                                icon: const Icon(Icons.add_alarm_rounded),
                                label: const Text('Custom Time'),
                              ),
                            ],
                          ),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: _reminderTimes.map((t) {
                              final slot = TimeSlotHelper.slotForTime(
                                t,
                                overrides: _timeSlotLabels,
                              );
                              return InputChip(
                                label: Text(
                                  '$slot • ${TimeSlotHelper.format12Hour(t)}',
                                ),
                                onDeleted: _reminderTimes.length > 1
                                    ? () => setState(() {
                                          _reminderTimes.remove(t);
                                          _timeSlotLabels.remove(t);
                                        })
                                    : null,
                              );
                            }).toList(),
                          ),
                          const SizedBox(height: 16),
                          DropdownButtonFormField<String>(
                            initialValue: _repeatFrequency,
                            decoration: const InputDecoration(
                              labelText: 'Repeat Frequency',
                              prefixIcon: Icon(Icons.repeat_rounded),
                            ),
                            items: const [
                              DropdownMenuItem(
                                value: 'daily',
                                child: Text('Every Day'),
                              ),
                              DropdownMenuItem(
                                value: 'specific_days',
                                child: Text('Specific Days of Week'),
                              ),
                              DropdownMenuItem(
                                value: 'every_other_day',
                                child: Text('Every Other Day'),
                              ),
                            ],
                            onChanged: (v) {
                              if (v != null) {
                                setState(() => _repeatFrequency = v);
                              }
                            },
                          ),
                          if (_repeatFrequency == 'specific_days') ...[
                            const SizedBox(height: 12),
                            Wrap(
                              spacing: 6,
                              children: [
                                for (final entry in const {
                                  1: 'Mon',
                                  2: 'Tue',
                                  3: 'Wed',
                                  4: 'Thu',
                                  5: 'Fri',
                                  6: 'Sat',
                                  7: 'Sun',
                                }.entries)
                                  FilterChip(
                                    label: Text(entry.value),
                                    selected:
                                        _selectedDays.contains(entry.key),
                                    onSelected: (sel) {
                                      setState(() {
                                        if (sel) {
                                          _selectedDays.add(entry.key);
                                          _selectedDays.sort();
                                        } else if (_selectedDays.length > 1) {
                                          _selectedDays.remove(entry.key);
                                        }
                                      });
                                    },
                                  ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  FilledButton.icon(
                    onPressed: _saving ? null : _save,
                    icon: const Icon(Icons.save_rounded),
                    label: Text(
                        _saving ? 'Saving...' : 'Save Medicine & Schedule'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCameraSection() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Scan Medicine Package Label',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 6),
              const Text(
                'Opens your laptop webcam or phone camera to capture and analyze the medicine packaging, followed by a mandatory verification step.',
              ),
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: _openScanner,
                icon: const Icon(Icons.document_scanner_rounded),
                label: Text(_verifiedScan == null
                    ? 'Open Medicine Scanner'
                    : 'Scan Again'),
              ),
              if (_verifiedScan != null && _verifiedScan!.isUserVerified) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppTheme.successGreen.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.verified_outlined,
                          color: AppTheme.successGreen),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Verified: ${_verifiedScan!.brandName ?? ""}'
                          '${_verifiedScan!.strength != null ? " (${_verifiedScan!.strength})" : ""}',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildVoiceSection() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Voice Medicine Entry',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              if (_locales.isNotEmpty)
                DropdownButtonFormField<String>(
                  initialValue: _selectedLocaleId,
                  decoration: const InputDecoration(
                    labelText: 'Speech Language',
                    prefixIcon: Icon(Icons.translate_rounded),
                  ),
                  items: _locales
                      .take(25)
                      .map((loc) => DropdownMenuItem(
                            value: loc.localeId,
                            child: Text(loc.name),
                          ))
                      .toList(),
                  onChanged: (v) => setState(() => _selectedLocaleId = v),
                ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: _toggleVoice,
                style: FilledButton.styleFrom(
                  backgroundColor:
                      _listening ? AppTheme.dangerRed : AppTheme.primaryTeal,
                ),
                icon: Icon(_listening ? Icons.stop_rounded : Icons.mic_rounded),
                label: Text(_listening
                    ? 'Stop Listening'
                    : 'Tap Microphone & Speak Medicine Name'),
              ),
              if (_voiceError != null) ...[
                const SizedBox(height: 10),
                Text(
                  _voiceError!,
                  style: const TextStyle(color: AppTheme.warningAmber),
                ),
              ],
              if (_recognizedSpeech.isNotEmpty) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryTeal.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Recognized: "$_recognizedSpeech"',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                      TextButton(
                        onPressed: () {
                          setState(() {
                            _nameCtrl.text = _recognizedSpeech;
                            _entryMethod = 'voice';
                          });
                        },
                        child: const Text('Use Name'),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
