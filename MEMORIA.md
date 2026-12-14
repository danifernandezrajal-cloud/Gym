# Memoria del proyecto

Contexto compartido entre chats. Léelo antes de empezar y actualízalo al terminar un trabajo:
cambia lo que ya no sea cierto en vez de añadir un diario. El repo es público: nada de claves,
contraseñas ni datos personales.

_Última actualización: 15 de diciembre de 2026_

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
| App: cuenta, crear reto, invitar, unirse y borrar cuenta | Hecho. Crear un reto, probado en un iPhone real; unirse desde otro teléfono, sin probar |
| Entrar con Apple | Funciona, probado en un iPhone real |
| Entrar con Google | Sin empezar; el botón solo sale con datos de ejemplo |
| Check-in con foto (fase 2) y foto de perfil compartida | Hecho; base de datos y app probadas por separado. Falta probarlo en un iPhone real |
| Mensajes, reacciones, resultados y avisos reales | Sin empezar |

## Siguiente paso

Probar a unirse a un reto desde otro iPhone con otra cuenta de Apple, y desactivar Email en los métodos de
acceso de Supabase. El lunes 21 de diciembre de 2026 empieza el primer reto real: ese día, hacer el primer
check-in de verdad y comprobar que el amigo ve la foto. Hasta entonces la app no deja hacer check-in.

Después, por orden: chat y reacciones, resultados y revancha, avisos.

## Decisiones tomadas

- Las reglas de un reto no cambian después de crearlo: se cancela y se crea otro.
- Empieza el lunes siguiente, en la zona horaria de quien lo crea. De 2 a 8 personas; si hay una sola, no empieza.
- Unirse es aceptar las reglas. Nadie entra, sale ni cancela una vez empezado.
- Hay que iniciar sesión para ver una invitación: en la app se entra con Apple y luego se mete el código.
- Los comodines y el mínimo del 90% no se muestran en los retos reales: el servidor aún no los tiene.
- Una visita cuenta en todos los retos de la persona, como mucho una al día. La foto no se puede cambiar después.
- Las visitas de más no pasan a otra semana.
- El servidor calcula horas, recuentos y ganadores; la app nunca.
- Al borrar una cuenta, los amigos conservan los retos ya empezados y esa persona queda como anónima.

- Poco texto en pantalla: cada dato una sola vez y sin párrafos explicativos. El onboarding gusta como está.
- Antes del día uno no hay botón de check-in, y en You no sale nunca. You no enseña estadísticas a cero.
- Apariencia System / Light / Dark en You; se guarda solo en el iPhone.

## Problemas conocidos

- Los tests de interfaz que usan datos de ejemplo fallan a veces: tocan un botón mientras el teclado aún se
  cierra y el toque se pierde. Es cosa del test, no de la app; al repetirlos pasan.
- Con un reto en marcha, la app aún no deja crear otro ni unirse a otro.
- Un reto terminado o que no llegó a empezar desaparece de la app hasta que haya resultados.
- Antes de publicar en la App Store: al borrar la cuenta hay que revocar también el acceso de Apple.

## Cómo trabajamos

- Hablar en español, claro y sin tecnicismos. El texto de la app va en inglés.
- Cambios de base de datos: siempre como migración en `supabase/migrations`, con pruebas.
- La conexión a Supabase está en `Config/Supabase.xcconfig.local`, que no se sube a GitHub. En un ordenador
  nuevo hay que crearlo a partir del `.example`; sin él, la app funciona con datos de ejemplo.
- Instrucciones técnicas para compilar y probar: [AGENTS.md](AGENTS.md).
