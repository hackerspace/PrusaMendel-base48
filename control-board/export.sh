set -x
set -e

kicad-cli sch export pdf --black-and-white \
	--output control-schem.pdf control.kicad_sch
kicad-cli pcb export pdf --black-and-white \
	--include-border-title --layers Edge.Cuts,F.Fab \
	--output control-fab.pdf control.kicad_pcb

kicad-cli pcb export gerbers --layers F.Cu,B.Cu,Edge.Cuts control.kicad_pcb
kicad-cli pcb export drill control.kicad_pcb

: \
  --drill-output=control-drill.ngc \
  --front-output=control-front.ngc \
  --back-output=control-back.ngc \
  --outline-output=control-outline.ngc \
  --extra-passes=3 \
  --pre-milling-gcode='G04 P5.00000 (Spindle needs more time to spin up)' \
  --post-milling-gcode='(MSG, Hola Prdel)' \
  --nom6 \

pcb2gcode \
  --drills-available=0.8,2.3,3.175 \
  --preamble-text=<(echo https://wiki.base48.cz/wiki/PCB_Milling) \
  \
  --front=control-F_Cu.gtl \
  --back=control-B_Cu.gbl \
  --drill=control.drl \
  --outline=control-Edge_Cuts.gm1 \
  \
  --basename=control \
  --software=linuxcnc \
  --metric=true \
  --metricoutput=true \
  --zero-start=true \
  \
  --al-probe-on='(MSG, Insert the milling tool)' \
  --al-probe-off='(MSG, Probe off)' \
  --al-front=true \
  --al-back=true \
  --al-x=4 \
  --al-y=4 \
  --al-probefeed=100 \
  \
  --zchange=25.0000 \
  --zsafe=2.0000 \
  --isolation-width=0.9 \
  --mill-feed=450 \
  --mill-speed=24000 \
  --offset=0.1500 \
  --zwork=-0.0700 \
  --drill-feed=100 \
  --drill-side=back \
  --drill-speed=12000 \
  --zdrill=-3.0000 \
  --bridges=0.8000 \
  --bridgesnum=4 \
  --cut-feed=200 \
  --cut-infeed=1.0000 \
  --cut-side=back \
  --cut-speed=24000 \
  --cutter-diameter=3.1750 \
  --zbridges=-0.0500 \
  --zcut=-1.7000

for i in control_{front,back,drill,outline}.ngc
do
	awk '/^M3/ {spindle=1} /^M5/ {spindle=0} \
		/^G04 P1.0/ {if (spindle) {print "G04 P10.0"; next}} {print}' <$i >x
	mv x $i
done

perl -ne '
	BEGIN { $f=\$b };
	/Change tool bit to drill size ([^)]+)/ and $f=\$p{$1};
	$$f.=$_;
	/Retract/ and %p and $f=\$d;
	/All done -- retract/ and $f=\$e;

	END { foreach my ($s, $g) (%p) {
		$n="drill_$s.ngc";
		open $h, ">$n" or die "$n: $!";
		print $h $b.$p{$s}.$e;
		warn "$n done\n";
	}}
' <control_drill.ngc
