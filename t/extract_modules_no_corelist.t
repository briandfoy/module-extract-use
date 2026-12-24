use strict;
use warnings;

# Some systems package Module::CoreList separately, so act as if it's
# not there.
BEGIN {
	unshift @INC, sub {
		die "Can't locate $_[1] in \@INC\n" if $_[1] eq 'Module/CoreList.pm';
		return;
		};
	}

use File::Spec::Functions qw(catfile rel2abs);
use Test::More;
use Test::Output qw(stdout_from);

require_ok( rel2abs( catfile( qw(examples extract_modules) ) ) );
ok ! exists $INC{'Module/CoreList.pm'}, 'Module::CoreList is not loaded';

my $file = catfile( qw(corpus OtherVersions.pm) );

my $output = eval { stdout_from { run( $file ) } };
like   $output, qr/^ - strict$/m,       'Lists the modules';
like   $output, qr/^3 module\(s\)$/m,   'Counts the modules';
unlike $output, qr/external/,           'Does not guess which modules are external';

is eval { stdout_from { run( '-l', $file ) } },
	"HTTP::Size\nYAML::Syck\nstrict\n", '-l works';

ok ! eval { run( '-e', $file ); 1 }, '-e dies';
is $@, "The -e switch needs Module::CoreList\n", '-e says what it needs';

done_testing();
