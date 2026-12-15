# Memoria del proyecto

Contexto compartido entre chats. Léelo antes de empezar y actualízalo al terminar un trabajo:
cambia lo que ya no sea cierto en vez de añadir un diario. El repo es público: nada de claves,
contraseñas ni datos personales.

_Última actualización: 16 de diciembre de 2026_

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
| Chat, reacciones, resultados, revancha, salir o cancelar | Hecho; base de datos y app probadas por separado. Falta probarlo en iPhones reales |
| Elegir el día de empiece, empezar ya, y crear o unirse a más retos desde dentro | Hecho; base de datos probada, la app sin compilar |
| Foto de grupo de cada reto | Hecho; solo la pone quien crea el reto y solo la ve el grupo. Base de datos probada; la app, sin compilar |
| Avisos y toques ("nudges") | Hecho, pero no se envía nada hasta poner la clave de Apple en Supabase |

## Siguiente paso

Compilar la rama `claude/vibrant-cori-b0lxdb` en el Mac y probarla. Preparar TestFlight para que los amigos
instalen la app. Probar a unirse a un reto desde otro iPhone con otra cuenta de Apple, y desactivar Email en los
métodos de acceso de Supabase. El primer reto real (creado para el lunes 21) ya no empieza solo: espera a que entre
un amigo, y entonces se puede empezar ese mismo día con «Start today».

Para activar los avisos: crear en la web de Apple Developer una clave de tipo APNs y ponerla en Supabase (Edge Functions >
Secrets) como `APNS_PRIVATE_KEY`, `APNS_KEY_ID` y `APNS_TEAM_ID`. Luego, probarlos en un iPhone real.

Para que los amigos instalen la app hace falta TestFlight: propuesto, sin empezar.

En la rama `claude/vibrant-cori-b0lxdb`, sin poder compilar: colores nuevos (verde, dorado, color por amigo,
confeti), foto de grupo, elegir el día de empiece, «Start today» y el botón «+» de Today para crear otro reto o
unirse con un código. Falta compilarlo en el Mac, pasar los tests y revisar cómo se ve.

## Decisiones tomadas

- Las reglas de un reto no cambian después de crearlo: se cancela y se crea otro.
- Quien lo crea elige el día de empiece: hoy o cualquier día de los próximos 60. Las semanas son de 7 días desde
  ese día, sea el día de la semana que sea. Va en la zona horaria de quien lo crea. De 2 a 8 personas.
- Nunca empieza con una sola persona: si llega el día y nadie más ha entrado, espera y empieza el día que entra
  un amigo. Si pasan 30 días esperando, caduca. Con un amigo dentro, el creador puede empezarlo ese mismo día.
- Se puede estar en varios retos a la vez; se crean o se unen desde el «+» de Today.
- Unirse es aceptar las reglas. Nadie entra, sale ni cancela una vez empezado.
- Hay que iniciar sesión para ver una invitación: en la app se entra con Apple y luego se mete el código.
- Los comodines y el mínimo del 90% no se muestran en los retos reales: el servidor aún no los tiene.
- Una visita cuenta en todos los retos de la persona, como mucho una al día. La foto no se puede cambiar después.
- Los empates en el último puesto se muestran como empate; si todos van igual, nadie va último.
- Las visitas de más no pasan a otra semana.
- Gana quien más visitas tenga y paga quien menos. Los empates comparten puesto; si empatan todos, nadie gana ni paga.
- La revancha repite las reglas con una apuesta nueva. Solo puede haber una a la vez.
- Los avisos van agrupados y respetan las horas de silencio. Un toque al día por amigo y reto.
- El servidor calcula horas, recuentos y ganadores; la app nunca.
- Al borrar una cuenta, los amigos conservan los retos ya empezados y esa persona queda como anónima.

- Poco texto en pantalla: cada dato una sola vez y sin párrafos explicativos. El onboarding gusta como está.
- Formato tranquilo: tarjetas sin borde, sin líneas discontinuas, el rojo solo para hoy, el último puesto y avisos.
- Colores con significado: verde para una visita o semana hecha, dorado para quien gana, y cada amigo tiene su
  color (su avatar y su línea en la carrera). Confeti al completar la semana y al ver quién ganó, una sola vez.
- El botón de check-in solo sale cuando la visita contaría: ni antes del día uno, ni si ya has ido hoy, ni en el chat.
- En You no sale nunca. You no enseña estadísticas a cero.
- Apariencia System / Light / Dark en You; se guarda solo en el iPhone.
- La foto de grupo solo la pone, cambia o quita quien creó el reto. Sale en la cabecera de Round, en la cuenta
  atrás y en la lista de retos. Sin foto, se ve la inicial del reto en su color. La revancha empieza sin foto.

## Problemas conocidos

- Los tests de interfaz que usan datos de ejemplo fallan a veces: tocan un botón mientras el teclado aún se
  cierra y el toque se pierde. Es cosa del test, no de la app; al repetirlos pasan.
- Un reto terminado se ve durante 30 días; el que no llegó a empezar o se canceló desaparece sin explicación.
- La foto que demuestra que se pagó la apuesta y compartir el resultado siguen siendo solo de ejemplo.
- Antes de publicar en la App Store: al borrar la cuenta hay que revocar también el acceso de Apple.

## Cómo trabajamos

- Hablar en español, claro y sin tecnicismos. El texto de la app va en inglés.
- Cambios de base de datos: siempre como migración en `supabase/migrations`, con pruebas.
- La conexión a Supabase está en `Config/Supabase.xcconfig.local`, que no se sube a GitHub. En un ordenador
  nuevo hay que crearlo a partir del `.example`; sin él, la app funciona con datos de ejemplo.
- Instrucciones técnicas para compilar y probar: [AGENTS.md](AGENTS.md).
