# ARMA EL TRÁILER: une las tomas del juego (build/trailer/*.avi, grabadas con scenes/trailer/trailer_juego.tscn)
# con las secuencias (assets/secuencia01..04.mp4) y les pone música del juego (assets/audio/original/music_*.wav).
# Resultado: build/trailer/Palimpsestos_trailer.mp4 (1920x1080, 25 fps).
# Para cambiar el orden o cuánto dura cada parte, edita la lista $partes: archivo, segundo donde empieza, duración y
# música (m). Partes seguidas con la misma música la comparten sin cortes; entre músicas distintas hay un fundido.
# Con -relato se usa "El lado oscuro del relato" en vez de la música.
param(
	[string]$ffmpeg = 'C:\Users\yessg\ffmpeg\ffmpeg-9.1-essentials_build\bin\ffmpeg.exe',
	[switch]$relato
)

$raiz = Split-Path $PSScriptRoot -Parent
$t = Join-Path $raiz 'build\trailer'
$a = Join-Path $raiz 'assets'
$partes = @(
	@{ f = "$t\caminata.avi";    ini = 0.3; dur = 23.0; m = 'forest' },
	@{ f = "$a\secuencia01.mp4"; ini = 0.0; dur = 15.2; m = 'edge' },
	@{ f = "$t\lobos.avi";       ini = 0.2; dur = 12.0; m = 'combat' },
	@{ f = "$a\secuencia02.mp4"; ini = 0.0; dur = 17.4; m = 'corrupted' },
	@{ f = "$t\ranger.avi";      ini = 0.3; dur = 12.5; m = 'combat' },
	@{ f = "$a\secuencia03.mp4"; ini = 0.0; dur = 3.96; m = 'boss' },
	@{ f = "$t\lobo.avi";        ini = 0.2; dur = 15.0; m = 'boss' },
	@{ f = "$t\hyg.avi";         ini = 0.2; dur = 10.0; m = 'combat' },
	@{ f = "$t\mecanicas.avi";   ini = 0.2; dur = 10.5; m = 'ruins' },
	@{ f = "$t\stephy.avi";      ini = 0.2; dur = 6.2;  m = 'ruins' },
	@{ f = "$t\abuela.avi";      ini = 0.2; dur = 6.2;  m = 'ruins' },
	@{ f = "$a\secuencia04.mp4"; ini = 0.0; dur = 10.8; m = 'edge' }
)
$fundido = 0.4
$fundidoMusica = 1.2
$salida = Join-Path $t $(if ($relato) { 'Palimpsestos_trailer.mp4' } else { 'Palimpsestos_trailer_musica.mp4' })

$entradas = @()
$filtro = ''
for ($i = 0; $i -lt $partes.Count; $i++) {
	$p = $partes[$i]
	$entradas += @('-ss', "$($p.ini)", '-t', "$($p.dur)", '-i', $p.f)
	$filtro += "[$($i):v]scale=1920:1080:flags=lanczos,setsar=1,fps=25,format=yuv420p,settb=AVTB[v$i];"
}
# Fundidos encadenados entre partes; se anota en qué segundo empieza cada una.
$inicios = @(0.0)
$acum = $partes[0].dur
$prev = 'v0'
for ($i = 1; $i -lt $partes.Count; $i++) {
	$off = [Math]::Round($acum - $fundido, 3)
	$inicios += $off
	$out = "x$i"
	$filtro += "[$prev][v$i]xfade=transition=fade:duration=$($fundido):offset=$off[$out];"
	$acum = $acum + $partes[$i].dur - $fundido
	$prev = $out
}
$total = [Math]::Round($acum, 2)
$filtro += "[$prev]fade=t=in:st=0:d=0.8,fade=t=out:st=$([Math]::Round($total - 1.2, 2)):d=1.2,format=yuv420p[vout];"
$n = $partes.Count

if ($relato) {
	$entradas += @('-i', (Join-Path $a 'audio\narracion\El_lado_oscuro_del_relato.mp3'))
	$filtro += "[$($n):a]atrim=0:$total,afade=t=out:st=$([Math]::Round($total - 2.0, 2)):d=2.0[aout]"
} else {
	# Tramos de música: partes seguidas con la misma música se juntan en un solo tramo.
	$tramos = @()
	for ($i = 0; $i -lt $partes.Count; $i++) {
		$fin = if ($i -lt $partes.Count - 1) { $inicios[$i + 1] } else { $total }
		if ($tramos.Count -gt 0 -and $tramos[-1].m -eq $partes[$i].m) { $tramos[-1].fin = $fin }
		else { $tramos += @{ m = $partes[$i].m; ini = $inicios[$i]; fin = $fin } }
	}
	$etiquetas = ''
	for ($k = 0; $k -lt $tramos.Count; $k++) {
		$tr = $tramos[$k]
		$idx = $n + $k
		$entradas += @('-stream_loop', '-1', '-i', (Join-Path $a "audio\original\music_$($tr.m).wav"))
		# Cada tramo dura hasta el siguiente más el fundido, y entra/sale suave.
		$ini = [Math]::Max(0.0, $tr.ini - $fundidoMusica / 2)
		$largo = [Math]::Round(($tr.fin + $fundidoMusica / 2) - $ini, 3)
		$salidaF = [Math]::Round($largo - $fundidoMusica, 3)
		$ms = [int]([Math]::Round($ini * 1000))
		$filtro += "[$($idx):a]atrim=0:$largo,asetpts=PTS-STARTPTS,afade=t=in:st=0:d=$fundidoMusica,afade=t=out:st=$($salidaF):d=$fundidoMusica,adelay=$($ms)|$($ms)[m$k];"
		$etiquetas += "[m$k]"
	}
	$filtro += "$($etiquetas)amix=inputs=$($tramos.Count):normalize=0,atrim=0:$total,loudnorm=I=-15:TP=-1.5:LRA=11,afade=t=out:st=$([Math]::Round($total - 2.5, 2)):d=2.5[aout]"
}
& $ffmpeg -v error -y @entradas -filter_complex $filtro -map '[vout]' -map '[aout]' -c:v libx264 -pix_fmt yuv420p -color_range tv -profile:v high -preset medium -crf 19 -c:a aac -b:a 192k -ar 48000 -movflags +faststart $salida
Write-Host "Trailer: $salida ($total s)"
