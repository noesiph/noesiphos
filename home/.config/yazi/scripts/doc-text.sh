#!/bin/sh
f=$1; w=${2:-80}
case "$f" in
*.docx|*.DOCX) part='word/document.xml' ;;
*.pptx|*.PPTX) part='ppt/slides/slide*.xml' ;;
*) part='content.xml' ;;
esac
unzip -p "$f" "$part" 2>/dev/null |
	sed -e 's#</w:p>#\n#g; s#</a:p>#\n#g; s#</text:p>#\n#g; s#</text:h>#\n#g; s#<text:line-break/>#\n#g; s#<w:br/>#\n#g' \
	    -e 's/<[^>]*>//g' \
	    -e 's/&amp;/\&/g; s/&lt;/</g; s/&gt;/>/g; s/&quot;/"/g' -e "s/&apos;/'/g" |
	fold -s -w "$w"
