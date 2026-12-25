# Memoria del proyecto

Contexto compartido entre chats. Léelo antes de empezar y actualízalo al terminar un trabajo:
cambia lo que ya no sea cierto en vez de añadir un diario. El repo es público: nada de claves,
contraseñas ni datos personales.

_Última actualización: 22 de diciembre de 2026_

## Qué es

**allin** (proyecto `GymSwift`): app de iPhone en SwiftUI. Grupos de amigos se comprometen a ir al
gimnasio X veces por semana, lo demuestran con una foto y se juegan algo social (quien pierde paga la
cena). Sin dinero, ejercicios, calorías ni datos de salud.

## Dónde está cada cosa

- **App:** este repo, `danifernandezrajal-cloud/Gym` en GitHub, rama `main`. En el Mac: `~/Developer/GymSwift`.
- **Backend:** proyecto **GymShift** de Supabase (`ualbbveupbppxlgviggy`). Detalle en [supabase/README.md](supabase/README.md).
- **Página de invitación:** repositorio público `allingym/allingym.github.io` (organización gratuita de Daniel); en el Mac,
  `~/Developer/allin-web`. Ahí se pone el enlace público de TestFlight (`testFlight` en `join/index.html`); mientras esté
  vacío no sale el botón de instalar.
- **No confundir:** `~/Developer/Gym` es la app antigua en Expo y su Supabase es `Prove IT`. `Recall` es otro
  producto. No se tocan desde aquí.

## Estado

| Parte | Estado |
|---|---|
| Pantallas | Hechas, con datos de ejemplo |
| Base de datos, fase 1 (cuentas y retos) | Creada y probada en GymShift |
| App: cuenta, crear reto, invitar, unirse y borrar cuenta | Hecho. Crear un reto, probado en un iPhone real; unirse desde otro teléfono, sin probar |
| Unirse con un enlace (`allingym.github.io/join/#CÓDIGO`) | Hecho; página publicada y reconocida por Apple. Sale en la versión 4, sin subir. Falta probarlo en un iPhone real |
| Entrar con Apple | Funciona, probado en un iPhone real |
| Entrar con Google | Sin empezar; sin botón |
| Check-in con foto (fase 2) y foto de perfil compartida | Hecho; base de datos y app probadas por separado. Falta probarlo en un iPhone real |
| Chat, reacciones, resultados, revancha, salir o cancelar | Hecho; base de datos y app probadas por separado. Falta probarlo en iPhones reales |
| Elegir el día de empiece, empezar ya, y crear o unirse a más retos desde dentro | Hecho; ya funciona en un iPhone real. «Start today» sin probar (hace falta un amigo dentro) |
| Foto de grupo de cada reto | Hecho; solo la pone quien crea el reto y solo la ve el grupo. Se ve en un iPhone real |
| Reto sin objetivo semanal («No goal · most visits wins») | Hecho; base de datos probada y aplicada en GymShift, la app compila y pasan los tests. Falta probarlo en un iPhone real |
| Apuesta en dos partes, ganador y último | Hecho; base de datos probada y aplicada en GymShift (22-dic), la app compila. Sale en la versión 4, sin subir. Falta probarlo en un iPhone real |
| Denunciar y bloquear (lo pide Apple) | Hecho; base de datos probada y aplicada en GymShift (21-dic), la app compila y pasan los tests. Falta probarlo en iPhones reales |
| Avisos y toques ("nudges") | Hecho y activado (20-dic). Un toque entre dos iPhones reales (22-dic): Apple lo aceptó, pero no se vio; ver Problemas conocidos |

## Siguiente paso

El rediseño de navegación ya está en `main`, compila en el Mac y los tests (también los de interfaz, ya
adaptados a la página única del reto) pasan. La app ya está subida a App Store Connect
(22-dic). Probar a unirse a un reto desde otro iPhone con otra cuenta de Apple, y desactivar Email en los
métodos de acceso de Supabase. Los retos de prueba de Daniel («Viva Espana», «Va») esperan a que entre un amigo;
con uno dentro se pueden empezar ese mismo día con «Start today». Hay un reto de práctica temporal, «Practice Crew»
(código PRACTCRW), con tres amigos inventados (Ana, Beto y Carla, cuentas marcadas `practice` en el servidor) para
verlo en marcha en el iPhone: borrarlo, con esos tres, cuando Daniel lo diga.

Los avisos ya se envían: la clave APNs («all in push», Sandbox & Production) está en Supabase (Edge Functions >
Secrets) como `APNS_PRIVATE_KEY`, `APNS_KEY_ID` y `APNS_TEAM_ID`. Falta probarlos entre dos iPhones reales.

TestFlight: la versión 0.1.0 (3) se subió desde Xcode el 22 de diciembre, sin errores. Quien no sea del equipo en App
Store Connect entra como probador externo, y la primera versión pasa antes una revisión de Apple. Cada subida nueva
necesita subir el número `CURRENT_PROJECT_VERSION` en `project.yml` (la 4 ya está puesta en el proyecto, sin subir). Desde abril de 2027 Apple exige
compilar con Xcode 27.

## Decisiones tomadas

- Las reglas de un reto no cambian después de crearlo: se cancela y se crea otro.
- El objetivo semanal es de 3 a 6 visitas, o ninguno: entonces gana quien más va, sin mínimo. Sin objetivo no hay
  porcentajes, ni «te faltan X», ni semana completada; la clasificación enseña visitas. En la app se guarda como 7
  por semana (`GymRules.noGoal`) y en el servidor como vacío. Las versiones viejas de la app no entienden un reto
  sin objetivo: hay que actualizarla antes de crear uno.
- Quien lo crea elige el día de empiece: hoy o cualquier día de los próximos 60. Las semanas son de 7 días desde
  ese día, sea el día de la semana que sea. Va en la zona horaria de quien lo crea. De 2 a 8 personas.
- Nunca empieza con una sola persona: si llega el día y nadie más ha entrado, espera y empieza el día que entra
  un amigo. Si pasan 30 días esperando, caduca. Con un amigo dentro, el creador puede empezarlo ese mismo día.
- Se puede estar en varios retos a la vez; se crean o se unen desde el desplegable del nombre del reto.
- Se invita con un enlace; el código queda en pequeño como alternativa. Con la app instalada abre las reglas y «I'm in»;
  sin ella, una página explica cómo instalarla y hay que volver a tocar el enlace. Quien ya está dentro va a su reto. La
  dirección va dentro de la app (`InviteLink.host` y `GymSwift.entitlements`): cambiarla exige otra versión.
- Unirse es aceptar las reglas. Nadie entra, sale ni cancela una vez empezado.
- Por ahora no se pide iniciar sesión (rama `Lucas`): la app crea una cuenta anónima por detrás. Hace falta activar
  «Anonymous sign-ins» en Supabase; si no está activado, sale Entrar con Apple. Sin probar contra Supabase.
- Los comodines y el mínimo del 90% no se muestran en los retos reales: el servidor aún no los tiene.
- Una visita cuenta en todos los retos de la persona, como mucho una al día. La foto no se puede cambiar después.
- Los empates comparten número en la clasificación (1, 1, 3) y corona; si todos van igual, nadie va primero ni último («All level»).
- La apuesta son dos huecos libres, «👑 Winner…» y «🔴 Last place…»; basta con rellenar uno. Hay ideas para tocar, que se
  pueden cambiar, y el grupo decide a quién se paga (al ganador, a todos…) escribiéndolo. Al terminar, cada parte sale
  junto a su persona. Ya no se elige entre «Reward» y «Forfeit». Los retos anteriores solo tienen la frase entera.
- Idea para después, sin empezar: una foto de todos juntos el día que se paga, que marque el reto como pagado. Hay que
  decidir dónde se conserva, porque un reto terminado desaparece a los 30 días.
- Las visitas de más no pasan a otra semana.
- Gana quien más visitas tenga y paga quien menos. Los empates comparten puesto; si empatan todos, nadie gana ni paga.
- La revancha repite las reglas con una apuesta nueva. Solo puede haber una a la vez. Empieza en cuanto se crea
  (no el lunes siguiente), así que arranca el día que entra el primer amigo: una ronda detrás de otra, sin hueco.
- Los avisos van agrupados y respetan las horas de silencio. Un toque al día por amigo y reto. Las frases del toque
  las guarda el servidor (por clave); la app solo elige una, para que nadie mande cualquier texto como toque.
- El servidor calcula horas, recuentos y ganadores; la app nunca.
- Una reacción por persona y foto en cada chat: otra sustituye a la anterior (lo hace el servidor) y no vuelve a avisar.
- Denunciar: se mantiene pulsado un mensaje o una foto de otro, o se usa el menú «…» de su ficha. Se elige un motivo, se
  guarda en `private.reports` y deja de verse para quien denuncia. Daniel debe revisarlas en 24 horas (cómo, en
  supabase/README.md). Bloquear (también desde el «…» de la ficha o manteniendo pulsado): no ves sus mensajes ni fotos,
  no te llega ningún aviso suyo ni se le puede dar un toque; sus visitas siguen contando. Se desbloquea en la misma ficha.
- Al borrar una cuenta, los amigos conservan los retos ya empezados y esa persona queda como anónima.

- Poco texto en pantalla: cada dato una sola vez y sin párrafos explicativos. El onboarding gusta como está.
- Formato tranquilo: tarjetas sin borde, sin líneas discontinuas, el rojo solo para hoy, el último puesto y avisos.
- Navegación: menú abajo a la izquierda con Challenge y You, y botón de cámara aparte a la derecha, siempre visible.
  No hay pantalla de lista de retos: se abre uno por defecto y el nombre del reto es el título y el selector.
- Página del reto: solo dos cosas, la cuenta atrás hasta el final (con la apuesta) y quién va ganando. Arriba, una
  tarjeta pequeña en horizontal: un círculo con los días que quedan y, al lado, la apuesta, la semana y el reloj; debajo,
  «Open chat». La clasificación es un gráfico de carrera: un carril por persona con su foto avanzando hacia la meta (la
  ronda perfecta, o el que va primero si no hay objetivo), dorado y 👑 el primero, rojo el último, ✓ verde si fue hoy.
  Daniel eligió esta versión entre tres (el círculo grande ocupaba casi toda la pantalla). Al tocar un carril se abre la
  ficha de esa persona, gris y ya a su tamaño (sin tener que subirla): nombre con puesto y visitas, sus 7 días de esta
  semana (✓ los que fue, hoy marcado y cuántas le faltan), el botón del toque y una barra pequeña por semana. Se
  quitaron las casillas de números y las últimas fotos para que fuera corta. El toque está en la ficha
  de cada amigo: el botón «Nudge NAME» abre dentro de la misma ficha 5 frases de las 20, y «Other lines» reparte
  otras 5 (la ficha no sube a pantalla completa; antes había una lista entera y un desplegable, y no gustaron). El
  toque solo le llega a esa persona, como notificación: desde el 21 de diciembre ya no se publica en el chat del grupo
  (los que ya estaban se siguen viendo como tarjeta dorada). Uno al día por amigo y reto. El chat se abre con un botón en su propia
  pantalla (se vuelve con la flecha o deslizando desde el borde izquierdo); reglas e historial están en el desplegable del nombre. Sin foto del reto en la cabecera (quien lo creó la
  cambia desde Rules & history).
- Estilo: limpio tipo shadcn, fondo blanco con color (cada amigo el suyo, dorado quien gana, rojo el último), cristal
  (Liquid Glass) en menú, tarjetas y botones, y botón de cámara negro (blanco en modo oscuro). Confeti al completar la semana y al ver quién ganó.
- You no enseña estadísticas a cero.
- Apariencia System / Light / Dark en You; se guarda solo en el iPhone.
- La foto de grupo solo la pone, cambia o quita quien creó el reto. Sale en la cabecera de Round, en la cuenta
  atrás y en la lista de retos. Sin foto, se ve la inicial del reto en su color. La revancha empieza sin foto.

## Problemas conocidos

- El nombre del reto salía cortado («hristmas») al cambiar rápido de reto (22-dic). Se sacó del botón del menú, que iOS
  anima al cerrarse. No se pudo reproducir ni ver arreglado: comprobarlo en un iPhone real.
- Los avisos no se veían con allin abierta (22-dic): iOS los oculta si la app no pide mostrarlos. Ahora salen, salvo los
  mensajes del chat que se está leyendo (`PushDelegate`). Va en la versión 4. Falta comprobarlo en iPhones reales. Un
  aviso puede tardar hasta un minuto: el servidor los envía una vez por minuto.
- En el iPhone 17 los selfies del check-in salían girados (22-dic): el ángulo estaba fijo a 90° y ahora lo da iOS
  (`RotationCoordinator`). Va en la versión 4. Falta comprobarlo en un iPhone 17: el simulador no tiene cámara.
- La revisión de uso del 22-dic quedó a medias: se arregló lo encontrado (retos duplicados al tocar dos veces «Create
  challenge», la invitación dice cuándo empieza y que luego nadie sale, portada de la web), pero no se recorrió toda la app.
- Los tests de interfaz que usan datos de ejemplo fallan a veces: tocan un botón mientras el teclado aún se
  cierra y el toque se pierde. Es cosa del test, no de la app; al repetirlos pasan.
- Una vez, en el simulador, la app se quedó colgada (al 98% de procesador) al abrir y tocar varias veces seguidas
  el desplegable del nombre del reto y luego «Rules & history». Al repetirlo con calma no pasó. Vigilarlo en un iPhone real.
- Un reto terminado se ve durante 30 días. El que se canceló o caducó sin empezar desaparece, pero la app lo avisa
  una vez («“X” was cancelled» / «“X” never started»); a quien lo canceló no se le avisa.
- La foto que demuestra que se pagó la apuesta y compartir el resultado siguen siendo solo de ejemplo: salen
  únicamente con los datos de ejemplo, nunca en un reto real.
- Al borrar una cuenta hecha con Apple, la app pide a Apple confirmar y el servidor (función `revoke-apple`) quita el
  acceso de allin a ese Apple ID, como exige Apple. Si falla, la cuenta se borra igual. Necesita una segunda clave de
  Apple, con «Sign in with Apple», en Supabase como `APPLE_SIGNIN_KEY` y `APPLE_SIGNIN_KEY_ID`; sin ella no se revoca.

## Cómo trabajamos

- Hablar en español, claro y sin tecnicismos. El texto de la app va en inglés.
- Cambios de base de datos: siempre como migración en `supabase/migrations`, con pruebas.
- La conexión a Supabase está en `Config/Supabase.xcconfig.local`, que no se sube a GitHub. En un ordenador
  nuevo hay que crearlo a partir del `.example`; sin él, la app funciona con datos de ejemplo.
- Instrucciones técnicas para compilar y probar: [AGENTS.md](AGENTS.md).
