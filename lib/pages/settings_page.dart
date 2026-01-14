import 'package:flutter/material.dart';
import 'package:street_detection/l10n/app_localizations.dart';
import 'package:provider/provider.dart';
import '../services/settings_service.dart';
import '../services/log_service.dart';
import '../services/stream_service.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  late TextEditingController _urlController;
  late TextEditingController _leftOffsetController;
  late TextEditingController _rightOffsetController;
  String? _selectedBearingSource;
  double? _manualBearingValue;
  bool _isSaving = false;
  String? _errorMessage;
  String? _successMessage;

  @override
  void initState() {
    super.initState();
    final settingsService = Provider.of<SettingsService>(context, listen: false);
    final streamService = Provider.of<StreamService>(context, listen: false);
    _urlController = TextEditingController(text: settingsService.backendUrl);
    _leftOffsetController = TextEditingController(
      text: settingsService.leftObjectOffsetMeters.toStringAsFixed(1),
    );
    _rightOffsetController = TextEditingController(
      text: settingsService.rightObjectOffsetMeters.toStringAsFixed(1),
    );
    _selectedBearingSource = settingsService.bearingSource;
    _manualBearingValue = streamService.manualBearing;
  }

  @override
  void dispose() {
    _urlController.dispose();
    _leftOffsetController.dispose();
    _rightOffsetController.dispose();
    super.dispose();
  }

  Future<void> _saveUrl() async {
    setState(() {
      _isSaving = true;
      _errorMessage = null;
      _successMessage = null;
    });

    final settingsService = Provider.of<SettingsService>(context, listen: false);
    final logService = Provider.of<LogService>(context, listen: false);
    final l10n = AppLocalizations.of(context);

    final url = _urlController.text.trim();

    if (url.isEmpty) {
      setState(() {
        _errorMessage = l10n?.invalidUrl ?? 'Please enter a valid URL';
        _isSaving = false;
      });
      return;
    }

    final success = await settingsService.setBackendUrl(url);

    if (success) {
      setState(() {
        _successMessage = l10n?.settingsSaved ?? 'Settings saved successfully';
        _errorMessage = null;
      });
      logService.addSuccess(l10n?.backendUrlUpdated ?? 'Backend URL updated: $url');
      
      // Clear success message after 2 seconds
      Future.delayed(const Duration(seconds: 2), () {
        if (mounted) {
          setState(() {
            _successMessage = null;
          });
        }
      });
    } else {
      setState(() {
        _errorMessage = l10n?.saveFailed ?? 'Failed to save settings';
        _successMessage = null;
      });
      logService.addError(l10n?.saveFailed ?? 'Failed to save settings');
    }

    setState(() {
      _isSaving = false;
    });
  }

  Future<void> _saveOffsetSettings() async {
    setState(() {
      _isSaving = true;
      _errorMessage = null;
      _successMessage = null;
    });

    final settingsService = Provider.of<SettingsService>(context, listen: false);
    final streamService = Provider.of<StreamService>(context, listen: false);
    final logService = Provider.of<LogService>(context, listen: false);
    final l10n = AppLocalizations.of(context);

    try {
      // Parse and validate left offset
      final leftOffset = double.tryParse(_leftOffsetController.text.trim());
      if (leftOffset == null || leftOffset < 0 || leftOffset > 100) {
        setState(() {
          _errorMessage = 'Left object offset must be between 0 and 100 meters';
          _isSaving = false;
        });
        return;
      }

      // Parse and validate right offset
      final rightOffset = double.tryParse(_rightOffsetController.text.trim());
      if (rightOffset == null || rightOffset < 0 || rightOffset > 100) {
        setState(() {
          _errorMessage = 'Right object offset must be between 0 and 100 meters';
          _isSaving = false;
        });
        return;
      }

      // Save all settings
      final leftSuccess = await settingsService.setLeftObjectOffset(leftOffset);
      final rightSuccess = await settingsService.setRightObjectOffset(rightOffset);
      final bearingSuccess = await settingsService.setBearingSource(_selectedBearingSource ?? 'gps');
      
      // Save manual bearing if bearing source is manual
      if (_selectedBearingSource == 'manual' && _manualBearingValue != null) {
        streamService.setManualBearing(_manualBearingValue);
      } else if (_selectedBearingSource != 'manual') {
        streamService.setManualBearing(null);
      }

      if (leftSuccess && rightSuccess && bearingSuccess) {
        setState(() {
          _successMessage = 'Offset settings saved successfully';
          _errorMessage = null;
        });
        logService.addSuccess('Offset settings updated');
        
        Future.delayed(const Duration(seconds: 2), () {
          if (mounted) {
            setState(() {
              _successMessage = null;
            });
          }
        });
      } else {
        setState(() {
          _errorMessage = 'Failed to save some offset settings';
          _successMessage = null;
        });
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'Error saving offset settings: $e';
        _successMessage = null;
      });
    }

    setState(() {
      _isSaving = false;
    });
  }

  Future<void> _resetToDefault() async {
    final settingsService = Provider.of<SettingsService>(context, listen: false);
    final streamService = Provider.of<StreamService>(context, listen: false);
    final logService = Provider.of<LogService>(context, listen: false);
    final l10n = AppLocalizations.of(context);

    await settingsService.resetToDefault();
    _urlController.text = settingsService.backendUrl;
    _leftOffsetController.text = settingsService.leftObjectOffsetMeters.toStringAsFixed(1);
    _rightOffsetController.text = settingsService.rightObjectOffsetMeters.toStringAsFixed(1);
    _selectedBearingSource = settingsService.bearingSource;
    streamService.setManualBearing(null);
    _manualBearingValue = null;
    logService.addInfo(l10n?.resetToDefault ?? 'Reset to default settings');
    
    if (mounted) {
      setState(() {
        _successMessage = l10n?.resetToDefault ?? 'Reset to default';
        _errorMessage = null;
      });
      
      Future.delayed(const Duration(seconds: 2), () {
        if (mounted) {
          setState(() {
            _successMessage = null;
          });
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final settingsService = Provider.of<SettingsService>(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.settings),
      ),
      body: settingsService.isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Success/Error messages
                  if (_successMessage != null)
                    Container(
                      padding: const EdgeInsets.all(12),
                      margin: const EdgeInsets.only(bottom: 16),
                      decoration: BoxDecoration(
                        color: Colors.green.shade100,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.green),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.check_circle, color: Colors.green),
                          const SizedBox(width: 8),
                          Expanded(child: Text(_successMessage!, style: const TextStyle(color: Colors.green))),
                        ],
                      ),
                    ),
                  if (_errorMessage != null)
                    Container(
                      padding: const EdgeInsets.all(12),
                      margin: const EdgeInsets.only(bottom: 16),
                      decoration: BoxDecoration(
                        color: Colors.red.shade100,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.red),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.error, color: Colors.red),
                          const SizedBox(width: 8),
                          Expanded(child: Text(_errorMessage!, style: const TextStyle(color: Colors.red))),
                        ],
                      ),
                    ),

                  // Offset Settings Section
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.tune, color: Colors.orange),
                              const SizedBox(width: 8),
                              Text(
                                l10n.offsetSettings,
                                style: Theme.of(context).textTheme.titleLarge,
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          Text(
                            l10n.offsetSettingsDescription,
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                  color: Colors.grey[600],
                                ),
                          ),
                          const SizedBox(height: 16),
                          // Left Object Offset
                          TextField(
                            controller: _leftOffsetController,
                            decoration: InputDecoration(
                              labelText: l10n.leftObjectOffset,
                              hintText: '6.0',
                              prefixIcon: const Icon(Icons.arrow_back),
                              border: const OutlineInputBorder(),
                              helperText: l10n.leftObjectOffsetHint,
                            ),
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            enabled: !_isSaving,
                          ),
                          const SizedBox(height: 16),
                          // Right Object Offset
                          TextField(
                            controller: _rightOffsetController,
                            decoration: InputDecoration(
                              labelText: l10n.rightObjectOffset,
                              hintText: '2.0',
                              prefixIcon: const Icon(Icons.arrow_forward),
                              border: const OutlineInputBorder(),
                              helperText: l10n.rightObjectOffsetHint,
                            ),
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            enabled: !_isSaving,
                          ),
                          const SizedBox(height: 16),
                          // Bearing Source
                          Text(l10n.bearingSource),
                          const SizedBox(height: 8),
                          DropdownButton<String>(
                            value: _selectedBearingSource,
                            isExpanded: true,
                            items: [
                              DropdownMenuItem(value: 'gps', child: Text(l10n.gpsHeading)),
                              DropdownMenuItem(value: 'compass', child: Text(l10n.compass)),
                              DropdownMenuItem(value: 'manual', child: Text(l10n.manual)),
                            ],
                            onChanged: _isSaving ? null : (value) {
                              if (value != null) {
                                setState(() {
                                  _selectedBearingSource = value;
                                });
                              }
                            },
                          ),
                          if (_selectedBearingSource == 'manual') ...[
                            const SizedBox(height: 16),
                            Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(l10n.manualBearing),
                                      Slider(
                                        value: _manualBearingValue ?? 0.0,
                                        min: 0.0,
                                        max: 360.0,
                                        divisions: 72,
                                        label: '${(_manualBearingValue ?? 0.0).toStringAsFixed(0)}°',
                                        onChanged: _isSaving ? null : (value) {
                                          setState(() {
                                            _manualBearingValue = value;
                                          });
                                        },
                                      ),
                                    ],
                                  ),
                                ),
                                Text('${(_manualBearingValue ?? 0.0).toStringAsFixed(0)}°'),
                              ],
                            ),
                          ],
                          const SizedBox(height: 16),
                          ElevatedButton.icon(
                            onPressed: _isSaving ? null : _saveOffsetSettings,
                            icon: _isSaving
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(strokeWidth: 2),
                                  )
                                : const Icon(Icons.save),
                            label: Text(l10n.saveOffsetSettings),
                            style: ElevatedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 16),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  
                  // Backend URL Section
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.settings_ethernet, color: Colors.blue),
                              const SizedBox(width: 8),
                              Text(
                                l10n.backendSettings,
                                style: Theme.of(context).textTheme.titleLarge,
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          Text(
                            l10n.backendUrlDescription,
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                  color: Colors.grey[600],
                                ),
                          ),
                          const SizedBox(height: 16),
                          TextField(
                            controller: _urlController,
                            decoration: InputDecoration(
                              labelText: l10n.backendUrl,
                              hintText: 'http://192.168.1.100:8000',
                              prefixIcon: const Icon(Icons.link),
                              border: const OutlineInputBorder(),
                              helperText: l10n.backendUrlHint,
                            ),
                            keyboardType: TextInputType.url,
                            enabled: !_isSaving,
                          ),
                          const SizedBox(height: 16),
                          Row(
                            children: [
                              Expanded(
                                child: ElevatedButton.icon(
                                  onPressed: _isSaving ? null : _saveUrl,
                                  icon: _isSaving
                                      ? const SizedBox(
                                          width: 16,
                                          height: 16,
                                          child: CircularProgressIndicator(strokeWidth: 2),
                                        )
                                      : const Icon(Icons.save),
                                  label: Text(l10n.save),
                                  style: ElevatedButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(vertical: 16),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              OutlinedButton.icon(
                                onPressed: _isSaving ? null : _resetToDefault,
                                icon: const Icon(Icons.restore),
                                label: Text(l10n.reset),
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(vertical: 16),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  
                  // Info Card
                  Card(
                    color: Colors.blue.shade50,
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.info_outline, color: Colors.blue),
                              const SizedBox(width: 8),
                              Text(
                                l10n.important,
                                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                      fontWeight: FontWeight.bold,
                                    ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            l10n.backendUrlInfo,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}

