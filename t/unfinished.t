#!/usr/bin/perl
use strict;

use Test::More 1.0;
use File::Temp qw(tempfile);

my @classes = qw(Module::Extract::Use Module::Extract::Use::Moose);

my @warnings;
local $SIG{__WARN__} = sub { push @warnings, @_ };

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Code that isn't finished shouldn't make it die or warn
foreach my $class ( @classes ) {
	use_ok( $class );

	foreach my $code ( 'use', '{ use }', 'use base q', 'with q' ) {
		my( $fh, $file ) = tempfile( UNLINK => 1 );
		print {$fh} "use Foo;\n$code";
		close $fh;

		my @modules = eval { $class->new->get_modules( $file ) };
		is( $@, '', "$class does not die for <$code>" );
		is( $modules[0], 'Foo', "$class still finds the other module" );
		}
	}

is_deeply( \@warnings, [], 'There are no warnings' );

done_testing();
