import 'package:dowel/dowel.dart';

/// The dowel provider for Magic Location.
///
/// Contributes no commands. It exists because dowel `plugin:install` resolves
/// a plugin through `package:magic_location/cli.dart` and registers the class
/// named `<PascalCase package>DowelProvider` from it.
class MagicLocationDowelProvider extends DowelServiceProvider {
  @override
  String get providerName => 'magic_location';

  @override
  List<DowelCommand> commands() => <DowelCommand>[];
}
