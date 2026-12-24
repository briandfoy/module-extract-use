use strict;
use warnings;

# Act as if neither of the modules that can do the work are there.
BEGIN {
	my %hidden = map { $_, 1 } qw( Module/Extract/Use.pm Module/ExtractUse.pm );
	unshift @INC, sub {
		die "Can't locate $_[1] in \@INC\n" if $hidden{ $_[1] };
		return;
		};
	}

use File::Spec::Functions qw(catfile rel2abs);
use Test::More;
use Test::Output qw(stdout_from);

require_ok( rel2abs( catfile( qw(examples extract_modules) ) ) );

my $versions = catfile( qw(corpus PackageVersion.pm) );
my $others   = catfile( qw(corpus OtherVersions.pm) );

subtest 'neither module is installed' => sub {
	ok ! eval { run( $others ); 1 }, 'It dies';
	like $@, qr/^Install one of these modules/, 'It says what to do';
	like $@, qr/^\t\Q$_\E$/m, "It mentions $_"
		for qw( Module::Extract::Use Module::ExtractUse );
	};

# This does what the real Module::ExtractUse does: extract_use returns
# the object, and the object remembers the modules from every file. The
# names can include perl versions and variables.
{
package Local::ExtractUse;

my %modules = (
	$versions => [ qw(YAML::Syck LWP::Simple HTTP::Size Dotted), qw(5.013 v5 v5.10.1), 'Not::$interpolated' ],
	$others   => [ qw(strict YAML::Syck HTTP::Size) ],
	);

sub new         { bless { found => {} }, $_[0] }
sub extract_use { $_[0]{found}{$_}++ for @{ $modules{$_[1]} }; $_[0] }
sub array       { keys %{ $_[0]{found} } }
}

subtest 'only Module::ExtractUse is installed' => sub {
	local $INC{'Module/ExtractUse.pm'} = __FILE__;
	local @Module::ExtractUse::ISA = qw(Local::ExtractUse);

	my $output = eval { stdout_from { run( $versions, $others ) } };
	is $output, <<"OUTPUT", 'Each file has only its own modules' or diag $@;
Modules required by $versions:
 - Dotted
 - HTTP::Size
 - LWP::Simple
 - YAML::Syck
0 module(s) in core, 4 external module(s)

Modules required by $others:
 - HTTP::Size
 - YAML::Syck
 - strict (first released with Perl 5)
1 module(s) in core, 2 external module(s)

OUTPUT

	is eval { stdout_from { run( '-c', $others ) } },
		"requires 'HTTP::Size';\nrequires 'YAML::Syck';\nrequires 'strict';\n",
		'-c works without versions';
	};

ok ! exists $INC{'Module/Extract/Use.pm'}, 'Module::Extract::Use is not loaded';

done_testing();
