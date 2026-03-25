import 'package:drift/drift.dart';
import 'connection/connection_unsupported.dart'
    if (dart.library.js_interop) 'connection/connection_web.dart'
    if (dart.library.io) 'connection/connection_native.dart' as impl;

export 'package:drift/drift.dart' show Value;

part 'database.g.dart';

class Salones extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get nombre => text().withLength(min: 1, max: 100)();
  TextColumn get codigo => text().withLength(min: 1, max: 20)();
}

class Motivos extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get descripcion => text().withLength(min: 1, max: 100)();
}

class Tecnicos extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get nombre => text().withLength(min: 1, max: 100)();
  TextColumn get email => text().nullable()();
}

@DriftDatabase(tables: [Salones, Motivos, Tecnicos])
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(impl.openConnection());

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    beforeOpen: (details) async {
      if (details.wasCreated) {
        // Popular datos iniciales
        await batch((b) {
          b.insertAll(salones, [
            SalonesCompanion.insert(nombre: 'Salón Alicante', codigo: 'ALC01'),
            SalonesCompanion.insert(nombre: 'Salón Murcia', codigo: 'MUR01'),
            SalonesCompanion.insert(nombre: 'Salón Cartagena', codigo: 'CT01'),
            SalonesCompanion.insert(nombre: 'Salón Elche', codigo: 'ELC01'),
          ]);
          b.insertAll(motivos, [
            MotivosCompanion.insert(descripcion: 'Recaudación Semanal'),
            MotivosCompanion.insert(descripcion: 'Mantenimiento Preventivo'),
            MotivosCompanion.insert(descripcion: 'Avería Técnica'),
          ]);
          b.insertAll(tecnicos, [
            TecnicosCompanion.insert(nombre: 'Fulgencio Nicolás', email: const Value('fulgencio.nicolas@orenesgrupo.com')),
            TecnicosCompanion.insert(nombre: 'David Sánchez', email: const Value('david.sanchez@orenesgrupo.com')),
            TecnicosCompanion.insert(nombre: 'Juan Balsalobre', email: const Value('juan.balsalobre@orenesgrupo.com')),
            TecnicosCompanion.insert(nombre: 'Tomas Fonta', email: const Value('tomas.fonta@orenesgrupo.com')),
          ]);
        });
      }
    },
  );
}
