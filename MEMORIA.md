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
| Conexión de la app con Supabase | Sin empezar |
| Entrar con Apple y Google | Sin empezar; hay que configurar sus paneles |
| Check-in, chat, resultados y avisos reales | Sin empezar |

## Siguiente paso

Conectar la app con Supabase, empezando por entrar con Apple. Falta saber si hay cuenta de pago de
Apple Developer. Identificador de la app: `com.danielfernandezrajal.gymswift`.

Después, por orden: check-in con foto, chat y reacciones, resultados y revancha, avisos y borrado de cuenta.

## Decisiones tomadas

- Las reglas de un reto no cambian después de crearlo: se cancela y se crea otro.
- Empieza el lunes siguiente, en la zona horaria de quien lo crea. De 2 a 8 personas; si hay una sola, no empieza.
- Unirse es aceptar las reglas. Nadie entra, sale ni cancela una vez empezado.
- Hay que iniciar sesión para ver una invitación, así que en la app el inicio de sesión debe ir **antes**
  de ver el reto. Ahora va después.
- Una visita cuenta en todos los retos de la persona.
- El servidor calcula horas, recuentos y ganadores; la app nunca.
- Al borrar una cuenta, los amigos conservan los retos ya empezados y esa persona queda como anónima.

## Problemas conocidos

- El test de interfaz `testCheckInIsCameraOnlyWithOnePhoto` falla a veces en los pasos previos al check-in.
  Parece un problema de tiempos de espera; sin confirmar.
- Los códigos de la app son de ejemplo (`MADRID24`); los del servidor son 8 caracteres aleatorios.
- La app deja sitio a 3 amigos en un reto nuevo (`openSeats: 3`); el servidor permite 8 personas en total.

## Cómo trabajamos

- Hablar en español, claro y sin tecnicismos. El texto de la app va en inglés.
- Cambios de base de datos: siempre como migración en `supabase/migrations`, con pruebas.
- Instrucciones técnicas para compilar y probar: [AGENTS.md](AGENTS.md).
