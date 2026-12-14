# Memoria del proyecto

Contexto compartido entre chats. Léelo antes de empezar y actualízalo al terminar un trabajo:
cambia lo que ya no sea cierto en vez de añadir un diario. El repo es público: nada de claves,
contraseñas ni datos personales.

_Última actualización: 14 de diciembre de 2026_

## Qué es

**allin** (proyecto `GymSwift`): app de iPhone en SwiftUI. Grupos de amigos se comprometen a ir al
gimnasio X veces por semana, lo demuestran con una foto y se juegan algo social (quien pierde paga la
cena). Sin dinero, ejercicios, calorías ni datos de salud.

## Dónde está cada cosa

- **App:** este repo, `danifernandezrajal-cloud/Gym` en GitHub, rama `main`. En el Mac: `~/Developer/GymSwift`.
- **Backend:** proyecto **GymShift** de Supabase (`ualbbveupbppxlgviggy`). Detalle en [supabase/README.md](supabase/README.md).
- **No confundir:** `~/Developer/Gym` es la app antigua en Expo y su Supabase es `Prove IT`. `Recall` es otro
  producto. No se tocan desde aquí.

## Estado

| Parte | Estado |
|---|---|
| Pantallas | Hechas, con datos de ejemplo |
| Base de datos, fase 1 (cuentas y retos) | Creada y probada en GymShift |
| App: cuenta, crear reto, invitar, unirse y borrar cuenta | Hecho en código; sin probar aún con una cuenta real de Apple |
| Entrar con Apple | Falta activar Apple en el panel de Supabase y probarlo en el iPhone |
| Entrar con Google | Sin empezar; el botón solo sale con datos de ejemplo |
| Check-in, chat, resultados y avisos reales | Sin empezar |

## Siguiente paso

Activar Apple en Supabase (Authentication → Sign In / Providers → Apple, con
`com.danielfernandezrajal.gymswift` en Client IDs y sin clave secreta), desactivar Email y probar en un
iPhone real: entrar, crear un reto y unirse desde otro teléfono. Hay cuenta de pago de Apple Developer.

Después, por orden: check-in con foto, chat y reacciones, resultados y revancha, avisos.

## Decisiones tomadas

- Las reglas de un reto no cambian después de crearlo: se cancela y se crea otro.
- Empieza el lunes siguiente, en la zona horaria de quien lo crea. De 2 a 8 personas; si hay una sola, no empieza.
- Unirse es aceptar las reglas. Nadie entra, sale ni cancela una vez empezado.
- Hay que iniciar sesión para ver una invitación: en la app se entra con Apple y luego se mete el código.
- Los comodines y el mínimo del 90% no se muestran en los retos reales: el servidor aún no los tiene.
- Una visita cuenta en todos los retos de la persona.
- El servidor calcula horas, recuentos y ganadores; la app nunca.
- Al borrar una cuenta, los amigos conservan los retos ya empezados y esa persona queda como anónima.

## Problemas conocidos

- Los tests de interfaz que usan datos de ejemplo fallan a veces: tocan un botón mientras el teclado aún se
  cierra y el toque se pierde. Es cosa del test, no de la app; al repetirlos pasan.
- Con un reto en marcha, la app aún no deja crear otro ni unirse a otro.
- La foto de perfil se queda en el iPhone; todavía no se sube.
- Un reto terminado o que no llegó a empezar desaparece de la app hasta que haya resultados.
- Antes de publicar en la App Store: al borrar la cuenta hay que revocar también el acceso de Apple.

## Cómo trabajamos

- Hablar en español, claro y sin tecnicismos. El texto de la app va en inglés.
- Cambios de base de datos: siempre como migración en `supabase/migrations`, con pruebas.
- La conexión a Supabase está en `Config/Supabase.xcconfig.local`, que no se sube a GitHub. En un ordenador
  nuevo hay que crearlo a partir del `.example`; sin él, la app funciona con datos de ejemplo.
- Instrucciones técnicas para compilar y probar: [AGENTS.md](AGENTS.md).
