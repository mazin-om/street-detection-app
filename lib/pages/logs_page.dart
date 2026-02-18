import 'package:flutter/material.dart';
import 'package:street_detection/l10n/app_localizations.dart';
import 'package:provider/provider.dart';
import '../services/log_service.dart';

class LogsPage extends StatefulWidget {
  const LogsPage({super.key});

  @override
  State<LogsPage> createState() => _LogsPageState();
}

class _LogsPageState extends State<LogsPage> {

  Color _getLogColor(LogLevel level) {
    switch (level) {
      case LogLevel.error:
        return Colors.red;
      case LogLevel.warning:
        return Colors.orange;
      case LogLevel.success:
        return Colors.green;
      case LogLevel.info:
      default:
        return Colors.blue;
    }
  }

  IconData _getLogIcon(LogLevel level) {
    switch (level) {
      case LogLevel.error:
        return Icons.error;
      case LogLevel.warning:
        return Icons.warning;
      case LogLevel.success:
        return Icons.check_circle;
      case LogLevel.info:
      default:
        return Icons.info;
    }
  }

  @override
  void initState() {
    super.initState();
    // Listen to LogService changes
    Provider.of<LogService>(context, listen: false).addListener(_onLogsChanged);
  }

  @override
  void dispose() {
    Provider.of<LogService>(context, listen: false).removeListener(_onLogsChanged);
    super.dispose();
  }

  void _onLogsChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (l10n == null) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final logService = Provider.of<LogService>(context);
    
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.logs),
        actions: [
          IconButton(
            icon: const Icon(Icons.delete_outline),
            onPressed: () async {
              final shouldClear = await showDialog<bool>(
                context: context,
                builder: (dialogContext) => AlertDialog(
                  title: Text(l10n.clearLogs),
                  content: Text(l10n.clearLogsConfirm),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(dialogContext, false),
                      child: Text(l10n.cancel),
                    ),
                    TextButton(
                      onPressed: () => Navigator.pop(dialogContext, true),
                      child: Text(l10n.clear),
                    ),
                  ],
                ),
              );
              
              // Clear logs only if user confirmed
              if (shouldClear == true && mounted) {
                final service = Provider.of<LogService>(context, listen: false);
                service.clearLogs();
                // Force rebuild
                setState(() {});
              }
            },
            tooltip: l10n.clearLogs,
          ),
        ],
      ),
      body: logService.logs.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.list_alt,
                    size: 64,
                    color: Colors.grey[400],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    l10n.noLogs,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: Colors.grey[600],
                        ),
                  ),
                ],
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(8.0),
              itemCount: logService.logs.length,
              itemBuilder: (context, index) {
                final log = logService.logs[index];
                final color = _getLogColor(log.level);
                final icon = _getLogIcon(log.level);

                return Card(
                  margin: const EdgeInsets.symmetric(vertical: 4.0),
                  child: ListTile(
                    leading: Icon(icon, color: color),
                    title: Text(
                      log.message,
                      style: const TextStyle(fontSize: 14),
                    ),
                    subtitle: Text(
                      log.formattedTimestamp,
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey[600],
                      ),
                    ),
                    isThreeLine: false,
                  ),
                );
              },
            ),
    );
  }
}


