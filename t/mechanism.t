#!/usr/bin/perl
use strict;

use Test::More 1.0;
use File::Spec::Functions qw(catfile);

my $class = "Module::Extract::Use";
use_ok( $class );

my $file = catfile( qw(corpus Mechanisms.pm) );
ok( -e $file, "Test file [$file] is there" );

my $extor   = $class->new;
my $details = $extor->get_modules_with_details( $file );

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# There's one item for each way that something loads a module
is_deeply(
	[ sort map { join ' ', $_->mechanism, $_->direct } grep { $_->module eq 'Foo' } @$details ],
	[ 'base 0', 'no 1', 'parent 0', 'require 1', 'use 1' ],
	'There is one item for each mechanism'
	);

is_deeply(
	[ sort $extor->get_modules( $file ) ],
	[ qw(Foo OnlyRequire base parent) ],
	'get_modules has each name once'
	);

my( $only ) = grep { $_->module eq 'OnlyRequire' } @$details;
is_deeply( $only->imports, [], 'A require has no imports' );

done_testing();
