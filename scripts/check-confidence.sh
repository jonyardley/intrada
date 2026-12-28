#!/usr/bin/env bash
# The screen says Confidence, never score, which is printed music to a musician
# (tone of voice V4, #3204). Reads the string literals in the Swift app and the
# core. Code never seen on screen is skipped: comments, tests, interpolations,
# identifiers, assert messages, serde attributes, raw data and preview names.
#
# The roots are overridable so the self-test can point them at fixtures
# (scripts/tests/hygiene-checks-test.sh).

set -euo pipefail

cd "$(git rev-parse --show-toplevel)"

swift_root="${CONFIDENCE_SWIFT_ROOT:-ios/Intrada}"
core_root="${CONFIDENCE_CORE_ROOT:-crates/intrada-core/src}"

for root in "$swift_root" "$core_root"; do
  if [ ! -d "$root" ]; then
    echo "✗ check-confidence: no $root to read" >&2
    exit 2
  fi
done

# shellcheck disable=SC2016
scan='
our ($string, $parens);
$string = qr/"""(?:\\(??{$parens})|\\.|(?!""").)*+"""|"(?:\\(??{$parens})|\\.|[^"\\])*+"/s;
$parens = qr/\((?:(??{$string})|(??{$parens})|[^()"])*+\)/s;
my $unseen = qr{
    //[^\n]* | /\*.*?\*/ | r?(\#+)".*?"\g{-1} | \x27(?:\\.|[^\x27\\])\x27
  | \#\[serde\b[^\]]*\] | \b(?:field|identifier):\s*"[a-z_]+" | \w\["\w+"\] | \bcase\s+\w+\s*=\s*"\w+"
  | (?: \#Preview | \baccessibilityIdentifier | \.expect | \blogger\.\w+ | \b(?:fatalError|precondition|assertionFailure)
      | \b(?:panic|unreachable|(?:debug_)?assert(?:_eq|_ne)?)! | \bassert ) \s* $parens
}xs;

sub says_score {
  my ($code) = @_;
  while ($code =~ /$unseen|($string)/g) {
    my $text = $2 // next;
    my $inner = "";
    $text =~ s/\\($parens)/$inner .= "$1\n"; ""/ge;
    $text =~ s/\\[nrt]/ /g;
    $text =~ s/\{\w*(?::[^{}]*)?\}//g;
    return 1 if $text =~ /\bscore[sd]?\b/i && $text !~ /^"\w+(?:[._]\w+)+"$/;
    return 1 if says_score($inner);
  }
  return 0;
}

my @lines = split /\n/, $_, -1;
s{^#\[cfg\(test\)\]\n(?:#\[[^\n]*\n)*[^\n;]*\{\n.*?^\}}{$& =~ tr/\n//cdr}gmse;
while (/$unseen|($string)/g) {
  my ($text, $start) = ($2 // next, $-[2]);
  my $line = substr($_, 0, $start) =~ tr/\n//;
  next if $lines[$line] =~ m{//.*printed music};
  print "$ARGV:", $line + 1, ": $lines[$line]\n" if says_score($text);
}
'

hits=$(find "$swift_root" "$core_root" \( -name '*.swift' -o -name '*.rs' \) \
  ! -name 'tests.rs' ! -name '*_tests.rs' ! -path '*/tests/*' -print0 |
  xargs -0 perl -0777 -ne "$scan")

if [ -n "$hits" ]; then
  echo "✗ words on screen or spoken that say score (#3204):" >&2
  printf '%s\n' "$hits" | sed 's/^/    /' >&2
  echo '  Write "confidence" instead ("Confidence 3", "Confidence for G major").' >&2
  echo '  For a real printed score, end the line with: // printed music' >&2
  exit 1
fi
