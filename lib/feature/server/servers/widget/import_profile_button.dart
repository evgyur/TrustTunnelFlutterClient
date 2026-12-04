import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:trusttunnel/common/extensions/context_extensions.dart';
import 'package:trusttunnel/feature/routing/routing/widgets/scope/routing_scope.dart';
import 'package:trusttunnel/feature/server/servers/profile_json.dart';
import 'package:trusttunnel/feature/server/servers/widget/scope/servers_scope.dart';

class ImportProfileButton extends StatefulWidget {
  const ImportProfileButton({super.key});

  @override
  State<ImportProfileButton> createState() => _ImportProfileButtonState();
}

class _ImportProfileButtonState extends State<ImportProfileButton> {
  bool busy = false;

  Future<void> importProfile(bool fromFile) async {
    if (busy) return;
    final ru = Localizations.localeOf(context).languageCode == 'ru';
    final dependencies = context.dependencyFactory;
    final routing = RoutingScope.controllerOf(context, listen: false);
    final servers = ServersScope.controllerOf(context, listen: false);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => busy = true);
    try {
      final String? source;
      if (fromFile) {
        final result = await FilePicker.platform.pickFiles(type: FileType.any);
        if (result == null) return;
        final file = result.files.single;
        if (file.size > 65536) throw const FormatException();
        source = await file.xFile.readAsString();
      } else {
        source = (await Clipboard.getData(Clipboard.kTextPlain))?.text;
      }
      if (source == null || source.length > 65536) throw const FormatException();
      final name = await importProfileJson(source, dependencies);
      routing.fetchProfiles();
      servers.fetchServers();
      if (!mounted) return;
      messenger.showSnackBar(SnackBar(content: Text(ru ? 'Выбран профиль «$name»' : 'Selected profile: $name')));
    } catch (_) {
      if (mounted) {
        messenger.showSnackBar(SnackBar(content: Text(
          ru ? 'Не удалось импортировать. Нужен JSON-профиль TrustTunnel.' : 'Import failed. Use a TrustTunnel JSON profile.',
        )));
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ru = Localizations.localeOf(context).languageCode == 'ru';
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextButton(onPressed: busy ? null : () => importProfile(false), child: Text(ru ? 'Вставить JSON' : 'Paste JSON')),
        IconButton(
          tooltip: ru ? 'Открыть файл профиля' : 'Open profile file',
          onPressed: busy ? null : () => importProfile(true),
          icon: const Icon(Icons.folder_open),
        ),
      ],
    );
  }
}
