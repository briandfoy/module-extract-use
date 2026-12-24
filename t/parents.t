#!/usr/bin/perl
use strict;

use Test::More 1.0;
use File::Spec::Functions qw(catfile);

my $class = "Module::Extract::Use";
use_ok( $class );

my $file = catfile( qw(corpus Parents.pm) );
ok( -e $file, "Test file [$file] is there" );

my %mechanisms = (
	parent => [ qw(
		Several::One Several::Two List::One List::Two
		Option::Bareword Option::Quoted Option::Words
		) ],
	base   => [ qw(Mixed::One Mixed::Two) ],
	isa    => [ qw(Class::Block Class::Second Class::Statement) ],
	);

my $extor   = $class->new;
my $details = $extor->get_modules_with_details( $file );
ok( ! $extor->error, "No error for [$file]" );

foreach my $mechanism ( sort keys %mechanisms ) {
	my @found = grep { $_->mechanism eq $mechanism } @$details;
	is_deeply(
		[ map { $_->module } @found ],
		$mechanisms{$mechanism},
		"Found the superclasses from $mechanism"
		);
	is( scalar( grep { $_->direct } @found ), 0, "Nothing from $mechanism is direct" );
	}

is_deeply(
	[ sort $extor->get_modules( $file ) ],
	[ sort qw(parent base), map { @$_ } values %mechanisms ],
	'There is nothing else'
	);

my %versions = map { $_->module, $_->version } @$details;
is( $versions{'Class::Block'},     undef,    'No version for a class without one' );
is( $versions{'Class::Second'},    'v1.2.3', 'Found the v-string version in :isa' );
is( $versions{'Class::Statement'}, '1.5',    'Found the version in :isa' );

my %content = map { $_->module, $_->content } @$details;
is( $content{'Class::Block'}, 'class Parents::Class :isa(Class::Block)', 'content does not have the class body' );
is( $content{'Class::Second'}, 'class Parents::Second 1.23 :isa(Class::Second v1.2.3)', 'content does not have the class before it' );

done_testing();
