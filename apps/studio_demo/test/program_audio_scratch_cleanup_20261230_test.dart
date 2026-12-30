import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:studio_demo/program_audio_scratch_cleanup.dart';

List<int> _counts(ProgramAudioScratchCleanupReport report) => [
  report.removedSubdirectories,
  report.removedRootFiles,
  report.skippedEntries,
  report.failedEntries,
];

FileSystemEntityType _type(String path) =>
    FileSystemEntity.typeSync(path, followLinks: false);

File _demoMain() {
  final candidates = [
    File('apps/studio_demo/lib/main.dart'),
    File('lib/main.dart'),
  ];
  return candidates.firstWhere(
    (f) => f.existsSync(),
    orElse: () => File('apps/studio_demo/lib/main.dart'),
  );
}

void main() {
  late Directory temp;
  late Directory scratch;

  setUp(() {
    temp = Directory.systemTemp.createTempSync('program_audio_cleanup_');
    scratch = Directory('${temp.path}/program-audio')..createSync();
  });

  tearDown(() {
    if (temp.existsSync()) temp.deleteSync(recursive: true);
  });

  File write(String path, [String content = 'audio']) {
    final file = File(path);
    file.parent.createSync(recursive: true);
    file.writeAsStringSync(content);
    return file;
  }

  bool createLink(String path, String target) {
    try {
      Link(path).createSync(target);
      return true;
    } on FileSystemException catch (error) {
      final code = error.osError?.errorCode;
      // Windows: access denied or a required privilege is not held.
      if (Platform.isWindows && (code == 5 || code == 1314)) {
        markTestSkipped('Windows does not permit creating symbolic links.');
        return false;
      }
      rethrow;
    }
  }

  test('T1 removes only allowlisted stale directories and root files', () {
    final pcm = {
      'monitor-r1735560000000000-p1': 'mix.f32',
      'monitor-r1735560000000000-p2': 'region-0.f32',
      'g0': 'mix.f32',
      'g1-p3': 'mix.f32',
      'g2-s4-p5': 'mix.f32',
    };
    for (final entry in pcm.entries) {
      write('${scratch.path}/${entry.key}/${entry.value}');
    }
    write('${scratch.path}/mix.f32');
    write('${scratch.path}/region-0.f32');

    final report = cleanupStaleProgramAudioScratchDirectory(scratch.path);

    expect(_counts(report), [5, 2, 0, 0]);
    expect(scratch.existsSync(), isTrue);
    expect(scratch.listSync(followLinks: false), isEmpty);
    expect(_counts(cleanupStaleProgramAudioScratchDirectory(scratch.path)), [
      0,
      0,
      0,
      0,
    ]);
  });

  test('T2 preserves entries outside the allowlist', () {
    final preserved = <File>[];
    final directories = ['user-notes', 'monitor-custom', 'g-bad', 'g0-extra'];
    if (!Platform.isWindows) directories.add(r'user\g0');
    for (final name in directories) {
      preserved.add(write('${scratch.path}/$name/mix.f32', 'keep $name'));
    }
    for (final name in ['keep.txt', 'mix.f32.bak', 'notes.json']) {
      preserved.add(write('${scratch.path}/$name', 'keep $name'));
    }

    final report = cleanupStaleProgramAudioScratchDirectory(
      '${scratch.path}//',
    );

    expect(_counts(report), [0, 0, preserved.length, 0]);
    expect(preserved.length, Platform.isWindows ? 7 : 8);
    for (final file in preserved) {
      expect(file.existsSync(), isTrue, reason: file.path);
      expect(file.readAsStringSync(), startsWith('keep '));
    }
    for (final name in directories) {
      expect(_type('${scratch.path}/$name'), FileSystemEntityType.directory);
    }
  });

  test('T2 preserves allowlisted names of the wrong entity type', () {
    final regular = write('${scratch.path}/g0', 'regular file');
    final directory = Directory('${scratch.path}/mix.f32')..createSync();
    write('${directory.path}/keep.txt', 'keep');

    expect(_counts(cleanupStaleProgramAudioScratchDirectory(scratch.path)), [
      0,
      0,
      2,
      0,
    ]);
    expect(regular.readAsStringSync(), 'regular file');
    expect(File('${directory.path}/keep.txt').readAsStringSync(), 'keep');
  });

  test('T2 uses backslashes as separators only with Windows rules', () {
    if (Platform.isWindows) {
      write('${scratch.path}/g0/mix.f32');
      write('${scratch.path}/mix.f32');
      final windowsRoot = '${scratch.path}\\';
      expect(_counts(cleanupStaleProgramAudioScratchDirectory(windowsRoot)), [
        1,
        1,
        0,
        0,
      ]);
      return;
    }

    final posixNamed = write('${scratch.path}/user\\g0/mix.f32');
    write('${scratch.path}/g1\\');
    expect(
      _counts(
        cleanupStaleProgramAudioScratchDirectory(
          scratch.path,
          isWindowsOverride: false,
        ),
      ),
      [0, 0, 2, 0],
    );
    expect(posixNamed.existsSync(), isTrue);
    expect(File('${scratch.path}/g1\\').existsSync(), isTrue);

    // Exercise Windows separator rules on the same literal filesystem names.
    write('${scratch.path}/legacy\\region-3.f32');
    final windowsRoot = '${scratch.path}\\';
    expect(
      _counts(
        cleanupStaleProgramAudioScratchDirectory(
          windowsRoot,
          isWindowsOverride: true,
        ),
      ),
      [1, 1, 1, 0],
    );
    expect(File('${scratch.path}/g1\\').existsSync(), isTrue);
    expect(_type('${scratch.path}/user\\g0'), FileSystemEntityType.notFound);
    expect(
      _type('${scratch.path}/legacy\\region-3.f32'),
      FileSystemEntityType.notFound,
    );
  });

  test('T3 skips top-level symbolic links and leaves targets untouched', () {
    final externalDir = Directory('${temp.path}/external-dir')..createSync();
    final externalInside = write('${externalDir.path}/mix.f32', 'external');
    final externalFile = write('${temp.path}/external.f32', 'external file');
    final dirLink = '${scratch.path}/monitor-r1-p1';
    final fileLink = '${scratch.path}/mix.f32';
    if (!createLink(dirLink, externalDir.path)) return;
    if (!createLink(fileLink, externalFile.path)) return;

    final report = cleanupStaleProgramAudioScratchDirectory(scratch.path);

    expect(_counts(report), [0, 0, 2, 0]);
    expect(_type(dirLink), FileSystemEntityType.link);
    expect(_type(fileLink), FileSystemEntityType.link);
    expect(externalInside.readAsStringSync(), 'external');
    expect(externalFile.readAsStringSync(), 'external file');
  });

  test(
    'T3 refuses a symbolic-link scratch root with or without trailing slash',
    () {
      final externalDir = Directory('${temp.path}/external-root')..createSync();
      final kept = [
        write('${externalDir.path}/g0/mix.f32', 'external'),
        write('${externalDir.path}/monitor-r1-p1/mix.f32', 'external'),
        write('${externalDir.path}/mix.f32', 'external'),
        write('${externalDir.path}/region-0.f32', 'external'),
      ];
      final rootLink = '${temp.path}/linked-root';
      if (!createLink(rootLink, externalDir.path)) return;

      for (final path in [rootLink, '$rootLink/', '$rootLink//']) {
        expect(_counts(cleanupStaleProgramAudioScratchDirectory(path)), [
          0,
          0,
          0,
          0,
        ], reason: path);
        expect(_type(rootLink), FileSystemEntityType.link);
        for (final file in kept) {
          expect(file.readAsStringSync(), 'external', reason: file.path);
        }
      }
      for (final path in [rootLink, '$rootLink/', '$rootLink\\']) {
        expect(
          _counts(
            cleanupStaleProgramAudioScratchDirectory(
              path,
              isWindowsOverride: true,
            ),
          ),
          [0, 0, 0, 0],
          reason: path,
        );
      }
      for (final file in kept) {
        expect(file.existsSync(), isTrue);
      }
    },
  );

  test('T3 recursive removal does not follow nested symbolic links', () {
    final external = Directory('${temp.path}/external')..createSync();
    final kept = write('${external.path}/mix.f32', 'external');
    final stale = Directory('${scratch.path}/g0')..createSync();
    write('${stale.path}/region-0.f32');
    if (!createLink('${stale.path}/nested', external.path)) {
      return;
    }

    expect(_counts(cleanupStaleProgramAudioScratchDirectory(scratch.path)), [
      1,
      0,
      0,
      0,
    ]);
    expect(_type(stale.path), FileSystemEntityType.notFound);
    expect(kept.readAsStringSync(), 'external');
  });

  test('T4 empty, missing, and regular-file roots return an empty report', () {
    final regular = write('${temp.path}/regular-file', 'keep');
    final missing = '${temp.path}/does-not-exist';
    for (final path in [
      '',
      '   ',
      missing,
      '$missing/',
      regular.path,
      '${regular.path}/',
    ]) {
      late ProgramAudioScratchCleanupReport report;
      expect(
        () {
          report = cleanupStaleProgramAudioScratchDirectory(path);
        },
        returnsNormally,
        reason: 'root: "$path"',
      );
      expect(_counts(report), [0, 0, 0, 0], reason: 'root: "$path"');
    }
    expect(regular.readAsStringSync(), 'keep');
    expect(FileSystemEntity.typeSync(missing), FileSystemEntityType.notFound);
  });

  for (final failing in ['g0', 'mix.f32']) {
    test('T4 continues after deleting $failing throws FileSystemException', () {
      write('${scratch.path}/g0/mix.f32');
      write('${scratch.path}/monitor-r1-p1/mix.f32');
      write('${scratch.path}/mix.f32');
      write('${scratch.path}/region-0.f32');
      final kept = write('${scratch.path}/keep.txt', 'keep');
      final attempted = <String>[];

      late ProgramAudioScratchCleanupReport report;
      expect(() {
        report = cleanupStaleProgramAudioScratchDirectory(
          scratch.path,
          deleteEntryForTest: (entity) {
            final name = entity.path
                .split(
                  Platform.pathSeparator == r'\'
                      ? RegExp(r'[/\\]')
                      : RegExp('/'),
                )
                .last;
            attempted.add(name);
            if (name == failing) {
              throw FileSystemException(
                'simulated delete failure',
                entity.path,
              );
            }
            entity.deleteSync(recursive: entity is Directory);
          },
        );
      }, returnsNormally);

      expect(
        attempted,
        unorderedEquals(['g0', 'monitor-r1-p1', 'mix.f32', 'region-0.f32']),
      );
      expect(_counts(report), failing == 'g0' ? [1, 2, 1, 1] : [2, 1, 1, 1]);
      expect(
        _type('${scratch.path}/$failing'),
        isNot(FileSystemEntityType.notFound),
      );
      for (final name in ['g0', 'monitor-r1-p1', 'mix.f32', 'region-0.f32']) {
        if (name != failing) {
          expect(
            _type('${scratch.path}/$name'),
            FileSystemEntityType.notFound,
            reason: name,
          );
        }
      }
      expect(kept.readAsStringSync(), 'keep');
    });
  }

  test('T5 desktop host cleans the shared scratch directory before runApp', () {
    final mainFile = _demoMain();
    expect(mainFile.existsSync(), isTrue);
    final src = mainFile.readAsStringSync();

    expect(src, contains("import 'program_audio_scratch_cleanup.dart';"));
    final create = src.indexOf('Directory(root).createSync(recursive: true);');
    final assign = src.indexOf(
      r"final programAudioScratchDirectory = '$root/program-audio';",
    );
    final cleanup = src.indexOf(
      'cleanupStaleProgramAudioScratchDirectory(programAudioScratchDirectory);',
    );
    final run = src.indexOf('runApp(');
    final inject = src.indexOf(
      'programAudioScratchDirectory: programAudioScratchDirectory,',
    );

    expect(create, greaterThanOrEqualTo(0));
    expect(assign, greaterThan(create));
    expect(cleanup, greaterThan(assign));
    expect(run, greaterThan(cleanup));
    expect(inject, greaterThan(run));
    expect(
      'cleanupStaleProgramAudioScratchDirectory('.allMatches(src).length,
      1,
    );
    expect(
      src,
      isNot(contains(r"programAudioScratchDirectory: '$root/program-audio'")),
    );
    expect(
      src.substring(create, cleanup).replaceAll(RegExp(r'\s+'), ' '),
      r"Directory(root).createSync(recursive: true); "
      r"final programAudioScratchDirectory = '$root/program-audio'; ",
    );
  });
}
