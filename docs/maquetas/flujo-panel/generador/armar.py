#!/usr/bin/env python3
"""Arma proyecto/index.html con estilos, datos, pantallas, letra e iconos dentro.
Uso: python3 -I docs/maquetas/flujo-panel/generador/armar.py"""
import base64, pathlib
G = pathlib.Path(__file__).resolve().parent
b = lambda n: base64.b64encode((G / 'fuentes' / n).read_bytes()).decode()
caras = ''.join(f"@font-face{{font-family:JakartaE;font-weight:{w};src:url(data:font/woff2;base64,{b(f'jakarta-{w}.woff2')}) format('woff2')}}" for w in (500, 600, 700, 800))
caras += f"@font-face{{font-family:IconosE;src:url(data:font/woff2;base64,{b('iconos.woff2')}) format('woff2')}}"
js = '\n'.join((G / n).read_text() for n in ('piezas.js', 'datos.js', 'hoy_a.js', 'hoy_b.js', 'interruptores.js', 'hoy_c.js', 'propuesta.js', 'config.js', 'rediseno_a.js', 'rediseno_b.js', 'marco.js') if (G / n).exists())
js = f"const MAPA_FONDO='data:image/webp;base64,{base64.b64encode((G / 'fondo_mapbox.webp').read_bytes()).decode()}';\n" + f"const MAPA_DET='data:image/webp;base64,{base64.b64encode((G / 'fondo_mapbox_centro.webp').read_bytes()).decode()}';\n" + js
assert '</script' not in js
html = f'''<!DOCTYPE html>
<html lang="es"><head><meta charset="utf-8"><title>Express · Maqueta del panel</title>
<meta name="claude:search" content="Maqueta completa del panel administrativo de Express, en computadora y teléfono, con todas sus secciones, ventanas y botones. Incluye la propuesta «Pedidos y viajes», que junta viajes, envíos, restaurante y súper en una sola lista para asignar, reasignar, liberar, cancelar y reembolsar, la Configuración ordenada por módulos y el rediseño completo del panel (grupo R).">
<meta name="viewport" content="width=device-width,initial-scale=1">
<style>
{caras}
{(G / 'estilos.css').read_text()}</style></head><body>
<div id="marco"><div id="cab"><button class="men">Pantallas</button><h1>Panel de Express</h1><span id="cod"></span><span style="flex:1"></span><div class="sg" role="group" aria-label="Vista"><button data-vi="web">Computadora</button><button data-vi="tel">Teléfono</button><button data-vi="dos">Las dos</button></div></div><nav id="ind" aria-label="Pantallas"></nav><main id="esc"></main></div>
<script>
{{
const IC={(G / 'fuentes' / 'iconos.json').read_text().strip()};
{js}
}}
</script></body></html>
'''
(G.parent / 'proyecto' / 'index.html').write_text(html)
print('proyecto/index.html', len(html) // 1024, 'KB')
