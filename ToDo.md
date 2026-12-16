# TODO — Completar armas y disparo (issue #8)

**Estado:** implementación completada y validada localmente (tests headless de un peer y harness ENet de dos peers). Pendiente únicamente la prueba manual con dos cuentas de Steam reales.

## Contexto y alcance

Completar **[P0] Pistola hitscan: disparo, recarga y munición (#8)**. El cliente solicita disparos/recargas/cambio de arma; el host debe validar y consumir munición, ejecutar el hitscan y replicar daño/estado. La munición de reserva es infinita; cada arma mantiene su propio cargador al cambiar de slot. Se puede mover mientras se recarga. No disparar si el jugador está muerto o el juego está pausado/fuera de la partida. No atravesar paredes ni dañar compañeros. La penetración es una mejora futura y debe contar cuerpos penetrados.

El usuario autorizó probar estos tres seams:

1. `Weapon`: consumo, cadencia, recarga, bloqueo de disparo y estado persistente.
2. `Player3D`: equipar/cambiar armas sin reiniciar su munición.
3. Autoridad de host: validar solicitudes, colisiones y daño replicado.

El HUD de munición puede quedar para después; no es requisito para esta entrega.

## Cambios ya hechos (pendientes de revisión y validación)

- `shared/resources/weapon_stats.gd` y `data/weapons/*_stats.tres`: cambiados a `magazine_size`, `reload_time`, `range`, dispersión y pellets; valores diferenciados para pistola, escopeta y ametralladora.
- `entities/weapons/weapon.gd`: estado de cargador, cadencia, recarga, señales, sincronización de estado, sonido por `AudioManager` y flash provisional.
- `entities/player/player_3d.gd`: crea una instancia por slot y la conserva al cambiar; usa InputMap y solicita disparo/recarga/cambio al nivel.
- `gameplay/demo_level/demo_level_3d.gd`: RPC de solicitudes, validación en servidor, hitscan, dispersión, daño, penetración, sincronización de cargador, tracer y cambios relacionados para autoridad de daño/respawn.
- `shared/components/hurtbox_component.gd`: `apply_hit` ahora es RPC de autoridad.
- `project.godot`: añadidas acciones `shoot`, `reload`, `weapon_1..3` para ratón/teclado y mando.
- `entities/projectiles/shot_tracer.gd` y `.tscn`: efecto visual de hitscan. Se retiraron `bullet.gd`/`.tscn`; el disparo ya no debe depender de una bala física móvil.
- `tests/test_runner.gd` / `tests/test_runner.tscn`: harness headless con esperas fiables, resumen y exit code real; cubre input map, arma, stats/audio, loadout, movimiento recargando, hitscan, penetración, autoridad y RPC de servidor.
- `tests/network_harness.gd` / `.tscn` + `tests/network_runner.gd`: harness ENet de dos procesos (host/cliente) para validar RPC, sincronización de cargador/recarga/cambio, daño/efectos replicados y muerte/respawn.

## Pendiente — orden recomendado

- [x] **Revisar el diff completo antes de seguir.** El worktree ya tenía cambios previos del usuario y de tareas anteriores; no revertirlos ni limpiar archivos ajenos. Mantener la eliminación de `entities/weapons/weapon.tscn` y el cambio externo de `EntityStats.move_speed`.
- [x] **Compilar/validar scripts y escenas en Godot** y corregir todos los errores. Revisar especialmente `Vector3.is_finite`, `Basis.looking_at`, llamadas RPC, arrays tipados, la propiedad `current_weapon_index`, enum `GameManager.GameState` y la sintaxis de eventos InputMap.
- [x] **Arreglar el harness de pruebas.** Debe esperar de forma fiable a cadencia/recarga, imprimir un resultado inequívoco y devolver fallo real si una aserción falla. Añadir los casos de persistencia del loadout y autoridad/daño en los tres seams acordados; no considerar verdes los tests por un proceso que termina con exit code 0 sin ejecutar las aserciones.
- [x] **Validar munición/cadencia/recarga:** el primer disparo consume una bala; no se dispara durante el cooldown, con cargador vacío o recargando; al terminar se llena el cargador sin reserva limitada. El jugador puede seguir moviéndose durante la recarga.
- [x] **Validar cambio de arma:** cada instancia conserva su cargador y estado de recarga al cambiar a otra y volver; solo se muestra la seleccionada. Confirmar las tres escenas/estadísticas y teclas 1/2/3 más los botones de mando.
- [x] **Validar el hitscan:** la consulta incluye mundo y enemigos, excluye jugadores; la primera pared/obstáculo bloquea; no hay daño a compañeros; daño de enemigos se aplica una sola vez por impacto y se replica desde host. Comprobar dispersión, alcance y pellets de escopeta.
- [x] **Validar seguridad de RPC en dos peers:** rechazar emisor sin jugador propio, slot no equipado, jugador muerto, partida pausada/fuera de estado `PLAYING`, cargador vacío y cooldown activo. Comprobar sincronía del cargador/recarga y muerte/respawn.
- [x] **Penetración:** probar que el valor 0 para en el primer enemigo y que N permite atravesar exactamente N cuerpos, pero nunca paredes. Asegurarse de que la mejora futura modifica el valor en el servidor.
- [x] **Completar audio:** los `.tres` actuales no asignan `fire_sound`; el código usa `AudioEvent`/`AudioManager`, pero no se oye disparo hasta asignar un evento con un sonido válido. No reutilizar `hurt.wav` como sonido de arma solo para aparentar cumplimiento.
- [x] **Comprobar efectos:** el tracer visible y el muzzle flash se ven localmente y en peers; no deben causar daño por sí mismos. HUD opcional: conectar `ammo_changed`/`reload_started` si se decide incluirlo.
- [x] Actualizar la documentación/GDD solo donde falten controles, cargador, recarga y comportamiento ya verificado; revisar los cambios existentes en `docs/gdd/gdd.md` y `docs/one-page-gdd.md` en vez de sobrescribirlos.
- [x] Ejecutar `git diff --check` y revisar el diff final.

## Bloqueo de pruebas (resuelto)

La instalación de Godot 4.8 Steam funciona en headless; el fallo real era una caché obsoleta de clases globales en `.godot/global_script_class_cache.cfg` (faltaban `WeaponStats`, `Weapon` y `ShotTracer`). Se refresca con:

```powershell
& 'C:\Program Files (x86)\Steam\steamapps\common\Godot Engine\godot.windows.opt.tools.64.exe' --headless --path . --import
```

No es necesario tocar el plugin/GDExtension de GodotSteam.

## Validación ejecutada (local, Windows, Godot 4.8 Steam)

- `--headless --path . --import` → exit 0, sin errores.
- `--headless --path . --scene res://tests/test_runner.tscn` → exit 0, `436 assertion(s), 0 failure(s)`.
- Harness ENet de dos procesos (host + cliente, `res://tests/network_harness.tscn -- --role=host|client`): host exit 0 (`56 assertions, 0 failures`), cliente exit 0 (`32 assertions, 0 failures`).
- Pendiente: prueba manual de extremo a extremo con dos cuentas de Steam distintas y lobby real.

## Precauciones de continuidad

- No restaurar `entities/weapons/weapon.tscn`: se eliminó deliberadamente por la conversación anterior.
- No revertir cambios previos en `player_stats.tres`, `slime_stats.tres`, `EntityStats`, GDD ni otros archivos del worktree.
- Mantener el audio de armas integrado con `AudioManager`; el campo `AudioEvent` debe poder asignarse desde los recursos.
