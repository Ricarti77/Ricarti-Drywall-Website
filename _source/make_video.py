import sys, os, subprocess
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import media
ROOT = '/mnt/user-data/uploads/Ricarti Website 2027/'; OUT = '/home/claude/ricarti-drywall-website/images/m'
for vid, (src, start, dur, hdr, cap) in media.VIDEOS.items():
    tm = ('zscale=tin=arib-std-b67:min=bt2020nc:pin=bt2020:rin=tv:t=linear:npl=203,format=gbrpf32le,zscale=p=bt709,tonemap=hable:desat=0,zscale=t=bt709:m=bt709:r=tv,'
          if hdr else '')
    vf = tm + 'scale=720:1280:flags=lanczos,format=yuv420p'
    out = f'{OUT}/{vid}.mp4'
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-ss', str(start), '-t', str(dur), '-i', ROOT + src, '-an', '-vf', vf,
                    '-c:v', 'libx264', '-preset', 'veryfast', '-crf', '27', '-profile:v', 'high', '-movflags', '+faststart',
                    '-color_primaries', 'bt709', '-color_trc', 'bt709', '-colorspace', 'bt709', '-map_metadata', '-1', out], check=True)
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-ss', '0.6', '-i', out, '-frames:v', '1', '-q:v', '4', f'{OUT}/{vid}-poster.jpg'], check=True)
    print(vid, round(os.path.getsize(out) / 1e6, 2), 'MB')
