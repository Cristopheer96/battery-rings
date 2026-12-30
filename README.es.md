<p align="center"><img src="docs/icon.png" width="128" alt="Icono de Battery Rings"></p>

# Battery Rings

[![License: MIT](https://img.shields.io/badge/license-MIT-blue)](LICENSE)

La batería de tu **iPhone, iPad, AirPods, teclado, ratón y Mac** en widgets de escritorio y en un panel de la barra de menú de macOS.

[Sitio web](https://cristopheer96.github.io/battery-rings/) · [Read in English](README.md)

<p align="center">
  <img src="docs/widgets-light.png" width="380" alt="Widgets en modo claro">
  <img src="docs/widgets-dark.png" width="380" alt="Widgets en modo oscuro">
</p>

## Qué hace

- **Widgets de escritorio**, también disponibles en el Centro de notificaciones:
  - mediano: un anillo con su porcentaje por dispositivo, hasta ocho;
  - pequeño: anillos en cuadrícula, hasta nueve;
  - pequeño: un dispositivo a tu elección, en grande;
  - grande: una lista de hasta ocho dispositivos, con izquierdo y derecho de los AirPods.

  Los anillos se achican para que quepan todos, y el estuche de los AirPods sale como un dispositivo más. Un segundo widget, «Dispositivos elegidos», muestra solo los que elijas, en tu orden.
- **Panel en la barra de menú** con todos los dispositivos, incluidos izquierdo, derecho y estuche de los AirPods.
- **Avisos de batería baja**: una notificación cuando un dispositivo baja al nivel que elijas (del 5 % al 25 %), desde la campana del panel.
- Los anillos se ponen rojos con 20 % o menos y muestran un rayo mientras cargan.
- En inglés y español, según el idioma del sistema.

<p align="center"><img src="docs/panel.png" width="370" alt="Panel de la barra de menú"></p>

## De dónde salen las lecturas

| Dispositivo | Fuente | Notas |
|---|---|---|
| Mac | Fuentes de energía de IOKit (API pública) | |
| iPhone, iPad | `MobileDevice.framework` (privado) | Por USB o Wi‑Fi. El dispositivo debe confiar en este Mac; para Wi‑Fi, activa «Mostrar este iPhone al estar conectado a Wi‑Fi» en el Finder. |
| AirPods conectados al Mac | Propiedades privadas de batería de `IOBluetoothDevice` | Valores exactos. Si están cargando sale de sus anuncios Bluetooth LE. |
| AirPods cerca, sin conectar | Anuncios de proximidad Bluetooth LE de Apple | En pasos de 10 %, solo con el estuche abierto o los AirPods en uso. Solo se muestran modelos enlazados con este Mac. |
| Magic Keyboard, Mouse, Trackpad | IORegistry (`BatteryPercent`) | Solo mientras están conectados. |
| Teclados y ratones Bluetooth LE de otras marcas (Logitech MX, por ejemplo) | El servicio GATT estándar de batería, leído con Core Bluetooth | Solo mientras están conectados al Mac. |

Probado en macOS 27 con un iPhone por Wi‑Fi, AirPods, AirPods Max y un teclado y un ratón Logitech MX. Las demás rutas están implementadas, pero con menos pruebas.

Sin soporte: Apple Watch y accesorios que no informan su batería ni a macOS ni por Bluetooth LE.

## Requisitos

- macOS 14 o posterior.
- Xcode 16 o posterior para compilar.
- Un equipo de Apple Developer para firmar. Los widgets leen los datos de la app mediante un App Group, que necesita una compilación firmada.

## Compilar

```bash
git clone https://github.com/Cristopheer96/battery-rings.git
cd battery-rings
cp Config/Local.xcconfig.example Config/Local.xcconfig
```

Pon tu Team ID en `Config/Local.xcconfig` y luego:

```bash
./build.sh
open "build/Battery Rings.app"
```

Para agregar un widget, haz clic derecho en el escritorio, elige **Editar widgets** y busca «Battery Rings». Los widgets solo se actualizan mientras la app está abierta, por eso se abre al iniciar sesión; puedes apagarlo con **Abrir al iniciar sesión** en el panel.

## Limitaciones

- Depende de frameworks privados de Apple: una actualización de macOS puede romperla y no se puede distribuir en la Mac App Store.
- No hay binarios compilados: se compila desde el código.
- Las lecturas de AirPods cercanos son aproximadas. Si alguien cerca tiene el mismo modelo, gana la señal más fuerte.

## Estructura del proyecto

| Ruta | Qué contiene |
|---|---|
| `Sources/App` | App de barra de menú y fuentes de batería |
| `Sources/Widgets` | Extensión de WidgetKit |
| `Sources/Shared` | Resumen que la app le pasa a los widgets |
| `Config` | Info.plist, permisos y ajustes de compilación |
| `Scripts/make-icon.swift` | Dibuja el icono de la app en todos sus tamaños |

## Licencia

[MIT](LICENSE). Battery Rings no está afiliada a Apple. iPhone, iPad, AirPods, Mac y macOS son marcas de Apple Inc.
