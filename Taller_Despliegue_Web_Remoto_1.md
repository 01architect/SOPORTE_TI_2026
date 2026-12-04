# Taller — Publicar un sitio web en un servidor remoto

**Unidad Didáctica:** Soporte de TI · **Período:** 2026-II · **Modalidad:** virtual
**Docente:** Tec. Juan Esli Timoti Loayza Márquez
**IESTP "Carlos Salazar Romero"**

**Duración:** 2 horas pedagógicas · **Requisito:** taller anterior (nginx instalado y funcionando en la máquina virtual)

---

## 0. De qué trata este taller

En el taller anterior instalamos nginx **dentro** de la máquina virtual y vimos la página por
defecto. Eso ya es un servidor web, pero todavía trabajábamos *dentro* de la máquina: editábamos
el HTML con `nano`, en la misma consola donde corría el servidor.

**Nadie trabaja así en la vida real.**

Lo que ocurre de verdad es esto: usted escribe la página en **su computadora**, con su editor
cómodo, su navegador, sus pestañas. Y cuando está lista, la **sube** a una máquina que está en
otro sitio — un servidor en un centro de datos, al que solo llega por red. Esa máquina no tiene
pantalla, no tiene mouse, y usted nunca se sienta frente a ella.

Hoy vamos a reproducir exactamente ese escenario:

| En el mundo real | En nuestro taller |
|---|---|
| Su laptop de trabajo | **Windows** (el equipo que ya usa) |
| El servidor del hosting | **La máquina virtual Ubuntu** |
| Internet entre ambos | La red local de VirtualBox |
| El panel del hosting / SSH | `ssh` a la máquina virtual |
| FileZilla / cPanel / Git | `scp` desde PowerShell |

La diferencia entre lo que haremos hoy y contratar un hosting en Perú por S/ 25 al mes es
**la dirección IP y nada más**. Los comandos son idénticos.

> **El esquema general está en el diagrama `d1_modelo.png`:** dos máquinas, dos papeles.
> Una desarrolla, la otra publica.

---

## 1. Conceptos que hay que tener claros antes de empezar

No son definiciones de memoria. Son las cuatro ideas sin las cuales los comandos de hoy
parecen magia.

### 1.1 Servidor web

Un **servidor web** es un programa que está encendido todo el tiempo esperando peticiones.
Cuando alguien escribe una dirección en su navegador, ese navegador abre una conexión al
puerto 80 de la máquina y dice, en texto plano: *"dame el archivo /index.html"*. El servidor
web busca ese archivo en una carpeta del disco y lo devuelve.

**nginx es ese programa.** Nada más. No "hace" la página: la página ya existe como archivo;
nginx solo la entrega.

### 1.2 Raíz del documento (*document root*)

Es **la carpeta del disco que el servidor publica**. Todo lo que esté dentro es visible desde
internet; todo lo que esté fuera, no.

- En nuestra máquina: `/var/www/comercialandina`
- En un hosting compartido suele llamarse: `public_html` o `httpdocs`

Es el mismo concepto con otro nombre. Si pone un archivo ahí, está publicado. Si lo pone
en su carpeta personal, no lo está.

### 1.3 SSH

**SSH** (*Secure Shell*) es el protocolo que le da una **consola remota**: usted escribe en su
Windows y los comandos se ejecutan en la otra máquina. Todo lo que viaja va cifrado.

Ya lo usamos en la Semana 13. Hoy lo usaremos de verdad, para trabajo real.

### 1.4 SCP

**SCP** (*Secure Copy*) es **copiar archivos usando esa misma conexión SSH**. Es `cp`, pero
con una máquina al otro lado.

```
cp     archivo    carpeta/              ← copia dentro de la misma máquina
scp    archivo    usuario@IP:carpeta/   ← copia a otra máquina
```

La única diferencia es ese `usuario@IP:` delante del destino. Esto es importante: **no hay un
programa nuevo que aprender**; es el mismo comando de copiar con una dirección de red.

---

## 2. Lo que vamos a construir

Un sitio de dos páginas para una empresa ficticia, **Comercial Andina S.A.C.**, distribuidora
de Chimbote. No es un "hola mundo": tiene cabecera fija, portada con degradado, tarjetas que se
reacomodan solas según el ancho de la pantalla, cifras y pie. Es el tipo de sitio que un cliente
real pediría.

```
sitio/
├── index.html          ← portada
├── servicios.html      ← segunda página
└── css/
    └── estilos.css     ← los estilos, en archivo aparte
```

**Por qué el CSS va en archivo aparte:** porque dos páginas comparten el mismo diseño. Si
estuviera escrito dentro de cada HTML, habría que cambiar los colores dos veces. Separar
estructura (HTML) de presentación (CSS) es la primera regla del desarrollo web profesional.

Y además nos da algo que enseñar: **cuando suba el sitio y se le olvide la carpeta `css/`,
la página se verá sin estilos.** Es el error número uno de quien publica por primera vez,
y lo vamos a provocar a propósito más adelante.

---

## FASE 0 — Instalar nginx

*Se trabaja en la máquina virtual. Si ya lo hizo en el taller anterior, compruebe el Paso 0.4
y pase a la Fase 1.*

### Paso 0.1 — Actualizar la lista de paquetes

```bash
sudo apt update
```

**Qué hace y qué no:** `apt update` **no instala nada**. Solo descarga la lista actualizada de
qué paquetes existen y en qué versión, desde los repositorios configurados (en nuestro caso
`pe.archive.ubuntu.com`). Es como actualizar el catálogo antes de pedir.

Sin esto, `apt install` puede intentar descargar una versión que ya no está en el servidor y
fallar con un **404** — error muy común en una máquina recién instalada que lleva días apagada.

> `sudo apt upgrade` sería el siguiente paso lógico (instalar las actualizaciones), pero puede
> tardar varios minutos. Para este taller no hace falta.

### Paso 0.2 — Instalar nginx

```bash
sudo apt install -y nginx
```

- `install` descarga el paquete y lo configura.
- `-y` responde «sí» automáticamente a la pregunta de confirmación. En un script es
  imprescindible; a mano es cómodo.

Verá pasar algo así:

```
Leyendo lista de paquetes... Hecho
Se instalarán los siguientes paquetes NUEVOS:
  nginx nginx-common nginx-core
0 actualizados, 3 nuevos se instalarán, 0 para eliminar
Necesito descargar 612 kB de archivos.
...
Creando usuario del sistema «www-data»
Creando enlace simbólico /etc/systemd/system/multi-user.target.wants/nginx.service
```

**Dos cosas que vale la pena señalar de esa salida:**

1. **`nginx-common` y `nginx-core` son dependencias.** Usted pidió un paquete; apt resolvió solo
   que hacen falta tres. Esa resolución automática de dependencias es la razón de que en Linux
   no exista el «infierno de los instaladores».
2. **El enlace en `multi-user.target.wants`** significa que nginx queda **habilitado para
   arrancar solo** cada vez que encienda la máquina. En Debian y Ubuntu, instalar un servicio
   lo deja encendido y habilitado por defecto. No hay que hacer nada más.

### Paso 0.3 — Comprobar que está corriendo

```bash
systemctl status nginx
```

```
● nginx.service - A high performance web server and a reverse proxy server
     Loaded: loaded (/lib/systemd/system/nginx.service; enabled; preset: enabled)
     Active: active (running) since Fri 2026-09-11 09:14:22 -05; 18s ago
   Main PID: 1123 (nginx)
      Tasks: 3 (limit: 4596)
```

Lo que hay que leer, en orden:

| Dato | Qué significa |
|---|---|
| `Active: active (running)` | está encendido **ahora mismo** |
| `enabled` (en la línea Loaded) | arrancará solo al reiniciar la máquina |
| `Main PID: 1123` | el número del proceso, por si hay que buscarlo |

> **Si la pantalla se queda «colgada» y no vuelve el prompt:** no está colgada. `systemctl`
> abre la salida en un paginador. **Pulse `q` para salir.** Lo vimos en la Semana 13 y es la
> confusión número uno con este comando.

Las dos palabras clave, que no son lo mismo:

- **`active`** = está corriendo en este momento.
- **`enabled`** = arrancará solo cuando reinicie.

Un servicio puede estar `active` pero `disabled`: funciona hoy, y mañana al encender la máquina
el sitio está caído y nadie entiende por qué. Si ve `disabled`, corríjalo:

```bash
sudo systemctl enable nginx
```

### Paso 0.4 — Ver la página por defecto

Desde la propia máquina virtual, sin salir de la consola:

```bash
curl -I http://localhost
```

```
HTTP/1.1 200 OK
Server: nginx/1.24.0 (Ubuntu)
Content-Type: text/html
```

- `curl` es un navegador sin ventana: pide una dirección y muestra la respuesta.
- `-I` (i mayúscula) pide **solo las cabeceras**, no el contenido. Es la forma rápida de
  preguntar *«¿estás vivo y qué me respondes?»* sin llenar la pantalla de HTML.
- **`200 OK`** es la respuesta que buscábamos. Si ve `Connection refused`, nginx no está
  corriendo.

Y ahora desde el navegador de Windows, con la IP de la máquina:

```
http://192.168.1.47
```

Debe aparecer la página **«Welcome to nginx!»**. Esa página no la escribió nadie para usted:
viene en el paquete, está en `/var/www/html/index.nginx-debian.html`, y existe precisamente
para que pueda confirmar en diez segundos que el servidor funciona antes de tocar nada.

> **Si desde Windows no carga pero `curl` en la VM sí:** el problema no es nginx, es la red.
> Revise que el adaptador de VirtualBox esté en **Adaptador puente** (Paso 1).

### Paso 0.5 — El cortafuegos

Ubuntu trae **UFW** (*Uncomplicated Firewall*). En una instalación de escritorio viene apagado,
y por eso hasta aquí todo funcionó. En un servidor real **siempre estará encendido**, así que
conviene saber el comando.

```bash
sudo ufw status
```

Si responde `Status: inactive`, no hay nada que hacer y puede continuar.

Si estuviera activo, nginx registra sus propios perfiles al instalarse:

```bash
sudo ufw app list
```

```
Aplicaciones disponibles:
  Nginx Full
  Nginx HTTP
  Nginx HTTPS
  OpenSSH
```

| Perfil | Abre |
|---|---|
| `Nginx HTTP` | solo el puerto 80 |
| `Nginx HTTPS` | solo el puerto 443 |
| `Nginx Full` | los dos |

```bash
sudo ufw allow 'Nginx HTTP'
sudo ufw allow OpenSSH          # ¡nunca olvide este!
```

> **El error que cuesta un servidor:** activar el cortafuegos sin permitir OpenSSH primero.
> Se cierra el puerto 22, se corta su propia conexión, y si el servidor está en un centro de
> datos ya no hay forma de entrar. Es tan frecuente que los proveedores tienen una consola de
> emergencia solo para eso.

### Resumen de la Fase 0

```bash
sudo apt update
sudo apt install -y nginx
systemctl status nginx          # active (running) + enabled
curl -I http://localhost        # 200 OK
sudo ufw status                 # inactive en nuestra VM
```

Cinco comandos, y ya tiene un servidor web funcionando. **Lo que falta —y es todo el resto del
taller— es que sirva *su* sitio y no la página de bienvenida.**

---

## FASE 1 — Preparar el "hosting"

*Se trabaja en la máquina virtual, en su terminal.*

### Paso 1 — Averiguar la dirección del servidor

Antes de poder subir nada hay que saber **a dónde**.

```bash
ip -4 addr show | grep inet
```

Salida típica:

```
inet 127.0.0.1/8 scope host lo
inet 192.168.1.47/24 brd 192.168.1.255 scope global dynamic enp0s3
```

- `127.0.0.1` es **localhost**: la propia máquina hablando consigo misma. No sirve desde fuera.
- `192.168.1.47` es la dirección real en la red. **Esa es la que necesitamos.**

> Anote su IP. **No será 192.168.1.47**; cada máquina tiene la suya. Cada vez que en esta guía
> aparezca `192.168.1.47`, usted escribe la suya.

**Requisito:** la máquina virtual debe tener el adaptador de red en modo **Adaptador puente**
(ya lo configuramos en la Semana 13). En modo NAT la máquina ve a Windows, pero Windows no la
ve a ella, y nada de esto funciona.

### Paso 2 — Comprobar que SSH está escuchando

```bash
ss -tlnp | grep :22
```

```
LISTEN 0  128  0.0.0.0:22  0.0.0.0:*
```

Si no aparece nada:

```bash
sudo apt install -y openssh-server
sudo systemctl enable --now ssh
```

> **Recordatorio de la Semana 13:** `systemctl status ssh` puede decir `inactive (dead)` y aun
> así funcionar, porque Ubuntu 24.04 usa *activación por socket*: `ssh.socket` está despierto y
> levanta el servicio cuando llega la primera conexión. Por eso verificamos con `ss`, que
> muestra la realidad: quién está escuchando en el puerto.

### Paso 3 — Crear la carpeta del sitio

```bash
sudo mkdir -p /var/www/comercialandina
```

- `mkdir` = *make directory*.
- `-p` = crea también las carpetas intermedias que falten, y **no da error si ya existe**.
  Es el detalle que hace que un comando se pueda repetir sin romper nada: eso en producción
  se llama ser *idempotente*, y es una cualidad que se busca en todo script de despliegue.
- `sudo` porque `/var/www` pertenece a root.

**Por qué `/var/www`:** en Linux, `/var` guarda datos variables del sistema (registros, colas de
impresión, correo) y `/var/www` es, por convención de décadas, donde viven los sitios web. No es
obligatorio, pero cualquier administrador que llegue a su servidor los buscará ahí primero.

### Paso 4 — Dar la propiedad correcta

Aquí está el concepto que más se equivoca, así que vamos despacio.

```bash
sudo chown -R $USER:www-data /var/www/comercialandina
```

Desglose:

| Parte | Significado |
|---|---|
| `chown` | *change owner* — cambiar dueño |
| `-R` | recursivo: la carpeta y todo lo de adentro |
| `$USER` | variable del sistema con su nombre de usuario |
| `:www-data` | tras los dos puntos va el **grupo** |

**¿Quién es `www-data`?** Es el usuario con el que corre nginx. Un servicio nunca corre como
root: si alguien encontrara un fallo en nginx, se encontraría controlando un usuario sin
permisos, no la máquina entera. Esto se llama *principio de mínimo privilegio*.

Compruébelo:

```bash
ps aux | grep nginx
```

```
root      1123  nginx: master process /usr/sbin/nginx
www-data  1124  nginx: worker process
```

El proceso maestro es root (necesita abrir el puerto 80, que está reservado), pero **los
trabajadores, que son los que atienden al público, son `www-data`**.

Entonces el reparto queda así:

- **Dueño: usted.** Para poder subir y modificar archivos sin `sudo`.
- **Grupo: www-data.** Para que nginx pueda leerlos.

> Esto es exactamente el esquema del diagrama `d2_permisos.png`.

### Paso 5 — Poner los permisos de producción

```bash
sudo find /var/www/comercialandina -type d -exec chmod 755 {} \;
sudo find /var/www/comercialandina -type f -exec chmod 644 {} \;
```

Parece críptico. No lo es:

| Parte | Qué hace |
|---|---|
| `find /var/www/comercialandina` | recorre todo lo que hay ahí dentro |
| `-type d` / `-type f` | quédate solo con directorios / solo con archivos |
| `-exec chmod 755 {} \;` | por cada uno, ejecuta `chmod 755` sobre él |
| `{}` | se reemplaza por el nombre de cada elemento encontrado |
| `\;` | marca el final del comando; la barra es para que la consola no se coma el `;` |

**Y los números:**

```
        dueño   grupo   otros
755  =    7       5       5
         rwx     r-x     r-x

644  =    6       4       4
         rw-     r--     r--
```

- `r` (leer) vale 4 · `w` (escribir) vale 2 · `x` (ejecutar) vale 1. Se suman.
- En un **archivo**, `x` significa "se puede ejecutar como programa". Un HTML no es un programa,
  así que **no lleva x**: 644.
- En una **carpeta**, `x` significa otra cosa: "se puede entrar en ella". Sin esa `x` nadie puede
  abrir la carpeta, aunque pueda leerla. Por eso las carpetas sí llevan: 755.

**Y por qué nunca 777:** 777 da permiso de escritura a *cualquiera*. Si un atacante consigue
entrar al servidor con un usuario cualquiera, puede reescribir su sitio. Es el fallo de seguridad
más repetido en hostings mal configurados, y siempre aparece porque alguien tenía prisa y
"con 777 seguro funciona".

---

## FASE 2 — El sitio en Windows

*Se trabaja en Windows.*

### Paso 6 — Colocar la carpeta del sitio

Descomprima `sitio.zip` en un lugar cómodo, por ejemplo:

```
C:\Users\JuanLM\Documents\comercialandina\sitio\
```

Abra `index.html` con doble clic. **Debe verse el sitio completo, con colores y todo.**
Esto es importante: la página funciona ya en su disco, sin servidor. El HTML y el CSS no
necesitan nada para mostrarse.

> **Entonces, ¿para qué sirve el servidor?** Para que lo vea *otra persona*. Un archivo en su
> disco solo lo ve usted. Esa es toda la diferencia, y conviene decirla en voz alta en clase.

### Paso 7 — Mirar el código por dentro

Abra `css/estilos.css` con el Bloc de notas (o mejor, con Visual Studio Code). Vale la pena
detenerse en cuatro cosas, porque son las que separan un CSS de principiante de uno profesional:

**a) Variables en `:root`**

```css
:root {
  --azul:       #1b2a4a;
  --verde:      #1e8a8a;
  --radio:      10px;
}
```

Son **variables CSS**. Se usan con `var(--azul)`. Si mañana el cliente cambia el color
corporativo, se cambia **una línea** y se actualiza todo el sitio. Sin esto habría que buscar y
reemplazar el color en treinta sitios, y siempre se escapa uno.

**b) Caja de borde predecible**

```css
* { margin: 0; padding: 0; box-sizing: border-box; }
```

`box-sizing: border-box` hace que cuando usted dice "este bloque mide 300 px", mida 300 px
**incluyendo** su borde y su relleno. Por defecto CSS los suma por fuera, y es la causa clásica
de que los diseños se descuadren.

**c) Rejilla que se adapta sola**

```css
.tarjetas {
  display: grid;
  grid-template-columns: repeat(auto-fit, minmax(270px, 1fr));
  gap: 22px;
}
```

Léalo así: *"haz tantas columnas como quepan, cada una de 270 px como mínimo y repartiendo el
sobrante a partes iguales"*. En una pantalla ancha salen tres tarjetas por fila; en una tableta,
dos; en un teléfono, una. **Y no hemos escrito una sola regla para móvil.** Esto es *diseño
responsivo* de verdad.

**d) Transiciones**

```css
.tarjeta { transition: transform .15s, box-shadow .15s; }
.tarjeta:hover { transform: translateY(-3px); }
```

La tarjeta sube 3 píxeles al pasar el mouse, en 0,15 segundos. Son dos líneas y es lo que hace
que un sitio se sienta terminado.

---

## FASE 3 — Subir el sitio

*Se trabaja en Windows, en PowerShell.*

### Paso 8 — Probar la conexión primero

Abra PowerShell (tecla Windows → escriba `powershell` → Enter) y pruebe:

```powershell
ssh jloayza@192.168.1.47
```

La primera vez aparece:

```
The authenticity of host '192.168.1.47' can't be established.
ED25519 key fingerprint is SHA256:xK3p...
Are you sure you want to continue connecting (yes/no)?
```

Escriba `yes`.

**Qué está pasando aquí, porque es importante:** SSH le está diciendo *"nunca había hablado con
esta máquina; esta es su huella digital"*. Al responder `yes`, Windows la guarda en
`C:\Users\JuanLM\.ssh\known_hosts`. A partir de ahora, si alguna vez se conecta y la huella **no
coincide**, SSH se negará a continuar con un aviso grande y alarmante. Eso es una protección real
contra un atacante que se haya puesto en medio haciéndose pasar por su servidor.

Si entra y ve el prompt de Ubuntu: la conexión funciona. Salga con `exit`.

> Windows 10 y 11 traen `ssh` y `scp` de fábrica desde 2018. No hay que instalar PuTTY.

### Paso 9 — La subida

```powershell
scp -r C:\Users\JuanLM\Documents\comercialandina\sitio\* jloayza@192.168.1.47:/var/www/comercialandina/
```

Desglose completo:

| Parte | Significado |
|---|---|
| `scp` | el comando de copia segura |
| `-r` | recursivo: incluye la carpeta `css/` y lo que haya dentro |
| `...\sitio\*` | **origen**: todo lo que hay dentro de `sitio` |
| `jloayza@192.168.1.47` | **a qué máquina y con qué usuario** |
| `:` | separa la máquina de la ruta — este carácter es el corazón del comando |
| `/var/www/comercialandina/` | **destino**, ruta absoluta en el servidor |

Salida:

```
index.html                     100% 2847    1.2MB/s   00:00
servicios.html                 100% 2103    982KB/s   00:00
estilos.css                    100% 4612    2.1MB/s   00:00
```

**El `*` y la barra final importan:**

- `sitio\*` sube **el contenido** de la carpeta.
- `sitio` (sin asterisco) subiría **la carpeta entera**, y quedaría
  `/var/www/comercialandina/sitio/index.html` — un nivel de más, y el sitio daría 404.

Es un error tan frecuente que conviene equivocarse a propósito una vez en clase.

### Paso 10 — Verificar desde el servidor

Vuelva a la máquina virtual:

```bash
ls -la /var/www/comercialandina/
```

```
drwxr-xr-x 3 jloayza www-data 4096 ... .
drwxr-xr-x 4 root    root     4096 ... ..
drwxrwxr-x 2 jloayza jloayza  4096 ... css
-rw-rw-r-- 1 jloayza jloayza  2847 ... index.html
-rw-rw-r-- 1 jloayza jloayza  2103 ... servicios.html
```

**Mire con atención los archivos nuevos:** dicen `jloayza jloayza`, no `jloayza www-data`.
Los permisos que pusimos en el Paso 5 se aplicaron a **lo que había entonces**; los archivos
recién subidos nacen con el grupo por defecto del usuario.

Hay que volver a aplicarlos:

```bash
sudo chown -R $USER:www-data /var/www/comercialandina
sudo find /var/www/comercialandina -type d -exec chmod 755 {} \;
sudo find /var/www/comercialandina -type f -exec chmod 644 {} \;
```

> **Lección de producción:** por esto los despliegues se automatizan. Un paso manual que hay
> que repetir después de cada subida es un paso que algún día se olvidará.

---

## FASE 4 — Decirle a nginx que ese sitio existe

*Se trabaja en la máquina virtual.*

Los archivos ya están en el servidor, pero nginx todavía no sabe nada de ellos: sigue sirviendo
su página por defecto. Hay que darle de alta el sitio.

### Paso 11 — Escribir el bloque de servidor

```bash
sudo nano /etc/nginx/sites-available/comercialandina
```

Contenido:

```nginx
server {
    listen 80;
    server_name comercialandina.local;

    root  /var/www/comercialandina;
    index index.html;

    access_log /var/log/nginx/comercialandina_access.log;
    error_log  /var/log/nginx/comercialandina_error.log;

    location / {
        try_files $uri $uri/ =404;
    }
}
```

Línea por línea:

| Directiva | Qué hace |
|---|---|
| `listen 80` | atiende el puerto 80, el de HTTP |
| `server_name` | **a qué nombre responde este bloque** |
| `root` | la carpeta que publica |
| `index` | qué archivo servir cuando piden la carpeta, no un archivo concreto |
| `access_log` | registra cada visita, en un archivo propio de este sitio |
| `error_log` | registra los fallos de este sitio |
| `try_files $uri $uri/ =404` | busca el archivo pedido; si no, una carpeta con ese nombre; si tampoco, error 404 |

**La idea clave — `server_name`:** una sola máquina puede alojar decenas de sitios distintos en
la misma IP y el mismo puerto 80. nginx decide cuál servir leyendo el nombre que pidió el
navegador y buscando el bloque cuyo `server_name` coincida. Eso se llama **virtual host**, y es
literalmente la tecnología que hace posible el hosting compartido: su sitio y el de otros cien
clientes, en el mismo servidor, separados solo por esta línea.

**Por qué registros separados:** en un servidor con varios sitios, un único registro común es
inútil. Con uno por sitio, cuando un cliente llama diciendo "mi web va lenta", usted mira
*su* archivo.

Guarde con `Ctrl+O`, `Enter`, y salga con `Ctrl+X`.

### Paso 12 — Activar el sitio

```bash
sudo ln -s /etc/nginx/sites-available/comercialandina /etc/nginx/sites-enabled/
```

**`ln -s` crea un enlace simbólico**: un acceso directo. El archivo real sigue en
`sites-available`; en `sites-enabled` queda un apuntador a él.

¿Para qué esta complicación? Por una razón muy práctica:

- `sites-available` = **todos** los sitios que tiene configurados.
- `sites-enabled` = los que están **encendidos**. nginx solo lee esta carpeta.

Para apagar un sitio sin perder su configuración, basta con borrar el enlace:
`sudo rm /etc/nginx/sites-enabled/comercialandina`. El archivo original queda intacto, listo
para volver a enlazarse. Es la forma elegante de tener un interruptor.

Mientras estamos aquí, apaguemos el sitio por defecto, que estorba:

```bash
sudo rm /etc/nginx/sites-enabled/default
```

### Paso 13 — Comprobar antes de aplicar

```bash
sudo nginx -t
```

```
nginx: the configuration file /etc/nginx/nginx.conf syntax is ok
nginx: configuration file /etc/nginx/nginx.conf test is successful
```

**Este comando no se salta nunca.** Revisa la sintaxis sin tocar el servidor que está
funcionando. Si hay una llave sin cerrar o un punto y coma de menos, lo dice aquí — y le dice
el número de línea.

Si en vez de eso recargara directamente con una configuración rota, nginx se negaría a arrancar
y **el sitio se caería**. En un servidor de producción con clientes de verdad, eso son minutos
de caída por un error de tipeo.

> **Hágalo mal a propósito:** quite un `;`, ejecute `nginx -t`, lea el error, arréglelo. Es la
> forma de que la lección se quede.

### Paso 14 — Recargar

```bash
sudo systemctl reload nginx
```

**`reload`, no `restart`.** La diferencia importa:

| Comando | Qué hace |
|---|---|
| `restart` | mata el servidor y lo vuelve a levantar — **se cortan las conexiones en curso** |
| `reload` | relee la configuración y cambia los procesos trabajadores con elegancia — **nadie se entera** |

En producción se usa `reload` siempre que se pueda. `restart` se reserva para cuando se ha
actualizado el propio programa.

---

## FASE 5 — Llegar al sitio por su nombre

### Paso 15 — Primera prueba, por IP

Desde Windows, en el navegador:

```
http://192.168.1.47
```

**Debe aparecer el sitio de Comercial Andina.**

Funciona porque, al no coincidir el nombre pedido con ningún `server_name`, nginx sirve el
primer bloque que tiene — y ahora solo queda el nuestro.

### Paso 16 — El archivo hosts

Ahora queremos llegar escribiendo `comercialandina.local`, no una IP. En internet eso lo
resuelve el **DNS**: un sistema mundial de servidores que traducen nombres a direcciones. Aquí
no tenemos DNS, pero sí tenemos su antepasado.

Todo sistema operativo consulta primero un archivo local antes de preguntar al DNS. En Windows
está en:

```
C:\Windows\System32\drivers\etc\hosts
```

Para editarlo hace falta ser administrador:

1. Menú Inicio → escriba `bloc de notas`
2. **Clic derecho → Ejecutar como administrador**
3. Archivo → Abrir → pegue la ruta de arriba
4. Cambie el filtro de "Documentos de texto" a **"Todos los archivos"**, o no verá nada

Añada al final:

```
192.168.1.47    comercialandina.local
```

Guarde.

> **Si "Guardar" falla**, el Bloc de notas no se abrió como administrador. Este archivo está
> protegido justamente porque quien lo controla puede redirigir cualquier nombre de dominio a
> donde quiera — es un vector de ataque clásico del malware bancario.

### Paso 17 — Entrar por el nombre

```
http://comercialandina.local
```

Y ahora sí, el recorrido completo:

1. Windows busca `comercialandina.local` en `hosts` → encuentra `192.168.1.47`
2. El navegador conecta al puerto 80 de esa IP y pide la página **diciendo qué nombre buscaba**
3. nginx compara ese nombre con sus `server_name` → coincide con nuestro bloque
4. nginx sirve `/var/www/comercialandina/index.html`

> Esos son exactamente los cuatro saltos del diagrama `d3_nombre.png`. Los pasos 3 y 4 son
> idénticos en cualquier servidor del mundo; el paso 2 es lo único que aquí hacemos a mano
> y en internet hace el DNS.

**La única diferencia con un dominio real** (`comercialandina.pe`) es que en vez de su archivo
`hosts`, la traducción la haría un servidor DNS público al que usted le paga unos soles al año.
La máquina, nginx y los archivos serían los mismos.

---

## FASE 6 — El ciclo de trabajo real

Publicar una vez no es desplegar. Desplegar es hacerlo **cada vez que algo cambia**, sin romper
nada y sin pensarlo.

### Paso 18 — Cambiar algo y volver a subir

En Windows, edite `index.html`, por ejemplo el título:

```html
<h1>Distribución que llega<br>cuando tiene que llegar</h1>
```

Cambie el texto. Guarde. Suba **solo ese archivo**:

```powershell
scp C:\Users\JuanLM\Documents\comercialandina\sitio\index.html jloayza@192.168.1.47:/var/www/comercialandina/
```

Sin `-r`, porque es un archivo suelto. Refresque el navegador: el cambio está ahí.

> **Si no aparece:** `Ctrl+F5`. El navegador guarda copias en caché para ir más rápido y a veces
> le muestra la vieja. `Ctrl+F5` obliga a pedirlo todo de nuevo. Lo mencionamos porque hace
> perder horas a quien no lo sabe: creen que la subida falló cuando el archivo nuevo ya estaba
> en el servidor.

### Paso 19 — Provocar el error del CSS olvidado

Vamos a romperlo a propósito, en el servidor:

```bash
sudo mv /var/www/comercialandina/css /var/www/comercialandina/css_oculto
```

Refresque con `Ctrl+F5`. **El sitio aparece sin ningún estilo**: texto negro sobre blanco,
todo apilado. Feo, pero funcional — el HTML sigue intacto.

Esto es exactamente lo que ve quien sube su sitio y olvida la carpeta `css/`, y en los foros
aparece como *"subí mi web y se ve toda descuadrada"*. Ahora ya sabe diagnosticarlo de un
vistazo.

Devuélvalo:

```bash
sudo mv /var/www/comercialandina/css_oculto /var/www/comercialandina/css
```

### Paso 20 — Leer el registro del sitio

```bash
sudo tail -f /var/log/nginx/comercialandina_access.log
```

`tail -f` deja la pantalla abierta mostrando las líneas nuevas según llegan. Refresque el
navegador en Windows y mire:

```
192.168.1.20 - - [11/Sep/2026:10:32:11 -0500] "GET / HTTP/1.1" 200 2847 "-" "Mozilla/5.0 ..."
192.168.1.20 - - [11/Sep/2026:10:32:11 -0500] "GET /css/estilos.css HTTP/1.1" 200 4612 ...
```

Cada línea es una petición:

| Campo | Significado |
|---|---|
| `192.168.1.20` | **quién** pidió (la IP de su Windows) |
| `[11/Sep/...]` | **cuándo** |
| `"GET / HTTP/1.1"` | **qué** pidió |
| `200` | **cómo salió**: 200 = correcto |
| `2847` | bytes enviados |
| `"Mozilla/5.0..."` | con qué navegador |

Fíjese en que **una sola visita genera varias líneas**: una por el HTML y otra por el CSS. El
navegador lee el HTML, ve el `<link>` al CSS y vuelve a pedir.

Ahora pida algo que no existe:

```
http://comercialandina.local/precios.html
```

En el registro:

```
"GET /precios.html HTTP/1.1" 404 162
```

**404** es el `=404` que escribimos en `try_files`. Esos tres dígitos son el idioma del soporte
web — conviene saberlos:

| Código | Significa | Dónde está el problema |
|---|---|---|
| **200** | todo bien | — |
| **301 / 302** | redirección | configuración |
| **403** | prohibido | **permisos de archivo** |
| **404** | no existe | la ruta, o un archivo que no se subió |
| **500** | error interno | la aplicación del sitio |
| **502 / 504** | el servidor de atrás no responde | PHP, Node, base de datos |

> **El más revelador es el 403.** Si alguna vez ve un 403 en un archivo que sí existe, mire los
> permisos: casi siempre es que nginx (`www-data`) no puede leerlo. Es el Paso 5 mal hecho.

Salga de `tail -f` con `Ctrl+C`.

### Paso 21 — Automatizar el despliegue

Veinte caracteres de ruta escritos a mano cada vez es como se cometen errores. En producción
esto siempre está en un script. Use el `desplegar.ps1` incluido:

```powershell
# ============================================================
#  desplegar.ps1 — publica el sitio en el servidor
# ============================================================

# --- 1. Configuración: lo único que hay que cambiar ---------
$usuario  = "jloayza"
$servidor = "192.168.1.47"
$origen   = "$PSScriptRoot\sitio\*"
$destino  = "/var/www/comercialandina/"

# --- 2. Aviso de lo que se va a hacer ------------------------
Write-Host ""
Write-Host "  Publicando sitio" -ForegroundColor Cyan
Write-Host "  origen  : $origen"
Write-Host "  destino : $usuario@$servidor`:$destino"
Write-Host ""

# --- 3. La subida --------------------------------------------
scp -r $origen "$usuario@$servidor`:$destino"

# --- 4. Resultado --------------------------------------------
if ($LASTEXITCODE -eq 0) {
    Write-Host "  Sitio publicado correctamente." -ForegroundColor Green
} else {
    Write-Host "  Fallo la publicacion (codigo $LASTEXITCODE)." -ForegroundColor Red
}
```

Tres cosas que explicar, porque son hábitos profesionales:

- **`$PSScriptRoot`** es la carpeta donde está el propio script. Así funciona lo mismo en el
  disco de cualquiera, sin rutas fijas. Nunca escriba `C:\Users\JuanLM\...` dentro de un script
  que va a compartir.
- **`$LASTEXITCODE`** guarda el código de salida del último programa. **0 significa que terminó
  bien**; cualquier otro número, que falló. Todo programa de consola lo devuelve, y es la forma
  en que un script sabe si lo que hizo funcionó.
- **La configuración va arriba, separada.** Quien reutilice el script cambia cuatro líneas y
  no toca la lógica. Es la diferencia entre un script y un script que se puede usar dos veces.

Para ejecutarlo: clic derecho sobre el archivo → **Ejecutar con PowerShell**.

> Si Windows se niega diciendo que la ejecución de scripts está deshabilitada:
> ```powershell
> Set-ExecutionPolicy -Scope CurrentUser RemoteSigned
> ```
> Esta política permite ejecutar los scripts que usted escribió, pero exige firma a los
> descargados de internet. Es la configuración recomendada; no la quite del todo.

---

## FASE 7 — Qué separa esto de un hosting real

Lo que hicimos hoy **es** un despliegue. Lo que falta para que sea producción es esto:

| Pieza | En este taller | En un hosting real |
|---|---|---|
| Dirección | IP + archivo `hosts` | dominio registrado + DNS |
| Carpeta | `/var/www/comercialandina` | `public_html` o `/var/www/midominio` |
| Acceso | SSH con contraseña | SSH **con llave**, sin contraseña |
| Subida | `scp` a mano | SFTP, Git, o despliegue automático |
| Cifrado | HTTP (puerto 80) | HTTPS con certificado Let's Encrypt |
| Caídas | se cae y usted no se entera | monitoreo que avisa |
| Copias | ninguna | respaldo automático diario |

**Los tres saltos que vale la pena comentar en clase:**

**1. Llaves SSH en vez de contraseña.** Se genera una pareja de llaves con `ssh-keygen`, se
copia la pública al servidor y a partir de ahí entra sin escribir contraseña — y de hecho se
desactiva el acceso por contraseña. Es más cómodo *y* más seguro, lo cual es raro. Un servidor
expuesto a internet recibe miles de intentos de contraseña al día; sin contraseña habilitada,
todos fallan de entrada.

**2. HTTPS con Let's Encrypt.** Certificado gratuito, renovación automática:

```bash
sudo apt install certbot python3-certbot-nginx
sudo certbot --nginx -d comercialandina.pe
```

Dos comandos, y certbot edita el bloque de nginx por usted. Hace años esto costaba dinero y
media mañana de trabajo.

**3. FTP contra SFTP.** Muchos hostings baratos todavía ofrecen FTP. **FTP manda la contraseña
en texto plano por la red.** Cualquiera en la misma red wifi puede leerla con un capturador de
paquetes.

Es exactamente el problema que vimos en la Semana 13 con **Telnet contra SSH**, repetido para
transferencia de archivos:

| Inseguro | Seguro | Qué protege |
|---|---|---|
| Telnet | **SSH** | la sesión de consola |
| FTP | **SFTP / SCP** | la transferencia de archivos |
| HTTP | **HTTPS** | lo que ve el visitante |

> **Regla práctica para el soporte técnico:** si un proveedor le ofrece FTP y no SFTP en 2026,
> eso dice algo sobre el resto de su infraestructura.

---

## Cierre — qué se llevan hoy

Un alumno que termine este taller puede, con un hosting contratado de verdad:

1. Conectarse por SSH y moverse por el servidor
2. Subir un sitio con `scp` y arreglar sus permisos
3. Dar de alta un dominio escribiendo un bloque de servidor
4. Verificar con `nginx -t` antes de aplicar, y recargar sin cortar el servicio
5. Leer el registro de accesos y diagnosticar un 403 o un 404

Eso no es un ejercicio de clase. **Es el trabajo.**

---

## Anexo A — Todos los comandos, en orden

```bash
# ---- En la máquina virtual: instalar ----
sudo apt update
sudo apt install -y nginx
systemctl status nginx                         # active (running) + enabled  ·  salir con q
curl -I http://localhost                       # 200 OK
sudo ufw status                                # si está activo: allow 'Nginx HTTP' y OpenSSH
```

```bash
# ---- En la máquina virtual: preparar ----
ip -4 addr show | grep inet                    # averiguar la IP
ss -tlnp | grep :22                            # comprobar SSH
sudo mkdir -p /var/www/comercialandina
sudo chown -R $USER:www-data /var/www/comercialandina
sudo find /var/www/comercialandina -type d -exec chmod 755 {} \;
sudo find /var/www/comercialandina -type f -exec chmod 644 {} \;
```

```powershell
# ---- En Windows: subir ----
ssh jloayza@192.168.1.47                       # probar conexión
scp -r C:\...\sitio\* jloayza@192.168.1.47:/var/www/comercialandina/
```

```bash
# ---- En la máquina virtual: publicar ----
sudo nano /etc/nginx/sites-available/comercialandina
sudo ln -s /etc/nginx/sites-available/comercialandina /etc/nginx/sites-enabled/
sudo rm /etc/nginx/sites-enabled/default
sudo nginx -t
sudo systemctl reload nginx
sudo chown -R $USER:www-data /var/www/comercialandina   # repetir tras cada subida
sudo tail -f /var/log/nginx/comercialandina_access.log
```

```
# ---- En Windows: el nombre ----
C:\Windows\System32\drivers\etc\hosts   (como administrador)
192.168.1.47    comercialandina.local
```

---

## Anexo B — Si algo falla

| Síntoma | Causa más probable | Qué hacer |
|---|---|---|
| `apt install` da **404** al descargar | lista de paquetes vieja | `sudo apt update` y reintentar |
| `systemctl status` parece colgado | es el paginador | pulsar `q` |
| `curl: Connection refused` | nginx no está corriendo | `sudo systemctl start nginx` |
| El sitio se cae al reiniciar la VM | el servicio está `disabled` | `sudo systemctl enable nginx` |
| `ssh: connect to host ... Connection refused` | SSH no está corriendo | `sudo systemctl enable --now ssh` |
| `ssh: ... No route to host` | adaptador en NAT, o VM apagada | poner **Adaptador puente** y reiniciar la VM |
| `scp: ... Permission denied` | la carpeta no es suya | repetir el `chown` del Paso 4 |
| `scp: ... No such file or directory` | la carpeta destino no existe | `sudo mkdir -p` en el servidor |
| Página en blanco | falta `index.html` o está mal el `root` | `ls` en la carpeta; revisar el bloque |
| **403 Forbidden** | nginx no puede leer el archivo | repetir el `chmod` del Paso 5 |
| **404** en todo | el `root` apunta mal, o se subió una carpeta de más | `ls /var/www/comercialandina/` |
| Sitio sin estilos | no se subió `css/` | subir con `-r` |
| `nginx -t` falla | error de sintaxis | leer el número de línea que indica |
| El cambio no se ve | caché del navegador | `Ctrl+F5` |
| `comercialandina.local` no resuelve | `hosts` mal guardado | reabrir el Bloc de notas **como administrador** |

---

## Anexo C — Lista de cotejo (evaluación)

| # | Criterio | Sí | No |
|---|---|---|---|
| 1 | Identifica la IP de su servidor y explica por qué no sirve `127.0.0.1` | ☐ | ☐ |
| 2 | Crea la carpeta del sitio con la propiedad y el grupo correctos | ☐ | ☐ |
| 3 | Explica por qué las carpetas van 755 y los archivos 644 | ☐ | ☐ |
| 4 | Sube el sitio completo con `scp -r` | ☐ | ☐ |
| 5 | Escribe un bloque de servidor con `server_name` y `root` correctos | ☐ | ☐ |
| 6 | Activa el sitio con `ln -s` y explica para qué sirve esa separación | ☐ | ☐ |
| 7 | Verifica con `nginx -t` **antes** de recargar | ☐ | ☐ |
| 8 | Llega al sitio por su nombre tras editar el archivo `hosts` | ☐ | ☐ |
| 9 | Interpreta una línea del registro de accesos | ☐ | ☐ |
| 10 | Diagnostica un 403 y lo relaciona con los permisos | ☐ | ☐ |

**Indicador de logro asociado:** instala, configura y verifica servicios de red en un sistema
operativo libre, aplicando criterios de seguridad.
