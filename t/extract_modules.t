use strict;
use warnings;

use Config;
use File::Spec::Functions qw(catfile rel2abs);
use Test::More;
use Test::Output qw(output_from stdout_from);

require_ok( rel2abs( catfile( qw(examples extract_modules) ) ) );

my $repeated = catfile( qw(corpus Repeated.pm) );
my $versions = catfile( qw(corpus PackageVersion.pm) );
my $others   = catfile( qw(corpus OtherVersions.pm) );

subtest 'each file has only its own modules' => sub {
	my( $first, $second ) = split /\n\n/, stdout_from { run( $repeated, $versions ) };

	like   $first,  qr/^Modules required by \Q$repeated\E:$/m, 'First file is first';
	like   $first,  qr/^ - constant /m,   'constant is in the first file';
	like   $second, qr/^Modules required by \Q$versions\E:$/m, 'Second file is second';
	like   $second, qr/^ - HTTP::Size$/m, 'HTTP::Size is in the second file';
	unlike $second, qr/^ - constant /m,   'constant is not in the second file';
	};

subtest 'counts' => sub {
	like stdout_from { run( $repeated ) },
		qr/^3 module\(s\) in core, 0 external module\(s\)$/m, 'All core';
	like stdout_from { run( $versions ) },
		qr/^0 module\(s\) in core, 4 external module\(s\)$/m, 'All external';
	like stdout_from { run( $others ) },
		qr/^1 module\(s\) in core, 2 external module\(s\)$/m, 'Some of each';
	};

subtest 'cpanfile' => sub {
	my @expected = (
		"requires 'Dotted', 'v1.2.3';",
		"requires 'HTTP::Size', '1.25';",
		"requires 'LWP::Simple', '6.1';",
		"requires 'YAML::Syck', '1.54';",
		"requires 'strict';",
		);

	foreach my $files ( [ $versions, $others ], [ $others, $versions ] ) {
		my $output = stdout_from { run( '-c', @$files ) };
		is_deeply [ sort split /\n/, $output ], \@expected,
			"Each module is there once with its highest version for @$files";
		}
	};

subtest 'lists' => sub {
	# do these twice because nothing should be left over from the first one
	foreach my $time ( qw(first second) ) {
		is stdout_from { run( '-l', $others, $others ) },
			"HTTP::Size\nYAML::Syck\nstrict\n", "-l works the $time time";
		is stdout_from { run( '-0', $others, $others ) },
			"HTTP::Size\000YAML::Syck\000strict\000", "-0 works the $time time";
		is stdout_from { run( '-j', $others, $others ) },
			qq([\n\t"HTTP::Size",\n\t"YAML::Syck",\n\t"strict"\n]\n), "-j works the $time time";
		is stdout_from { run( '-e', '-l', $others, $others ) },
			"HTTP::Size\nYAML::Syck\n", "-e works the $time time";
		}
	};

subtest 'prefers Module::Extract::Use' => sub {
	local $INC{'Module/ExtractUse.pm'} = __FILE__;
	no warnings 'once';
	local *Module::ExtractUse::new         = sub { bless {}, $_[0] };
	local *Module::ExtractUse::extract_use = sub { $_[0] };

	my $output = eval { stdout_from { run( '-l', $others ) } };
	is $output, "HTTP::Size\nYAML::Syck\nstrict\n", 'It does not use Module::ExtractUse' or diag $@;
	};

subtest 'look in PATH' => sub {
	local $ENV{PATH} = join $Config::Config{path_sep}, 't', 'corpus';

	my( $stdout, $stderr ) = output_from { run( '-b', 'Repeated.pm' ) };
	like $stdout, qr/^Modules required by \Q$repeated\E:$/m, 'Found the file';
	is   $stderr, '', 'Nothing in standard error';

	( $stdout, $stderr ) = output_from { run( '-b', 'not-there', 'Repeated.pm' ) };
	like $stdout, qr/^Modules required by \Q$repeated\E:$/m, 'Found the file after the missing one';
	is   $stderr, "Could not find not-there\n", 'It says which one is missing';
	};

done_testing();
