#!/usr/bin/perl
use strict;

use Test::More 1.0;
use File::Spec::Functions qw(catfile);

my $class = "Module::Extract::Use::Moose";
my $base  = "Module::Extract::Use";

use_ok( $class );

my $file = catfile( qw(corpus MooseThings.pm) );
ok( -e $file, "Test file [$file] is there" );

my @parents = qw(Parent::One Parent::Two Parent::Three);
my @roles   = qw(
	Role::Single Role::Words1 Role::Words2 Role::Parens
	Role::Options Role::AfterOptions Role::Conditional
	Role::OnlyParens
	);

subtest setup => sub {
	my $extor = $class->new;
	isa_ok( $extor, $class );
	isa_ok( $extor, $base );
	};

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# The main module shouldn't find these
subtest not_by_default => sub {
	my @modules = $base->new->get_modules( $file );
	is_deeply( \@modules, [qw(Moose)], "$base only finds the use" );
	};

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
subtest get_modules => sub {
	my $extor = $class->new;
	my @modules = sort $extor->get_modules( $file );
	ok( ! $extor->error, "No error for [$file]" );
	is_deeply( \@modules, [ sort 'Moose', @parents, @roles ], 'Found the parents and roles' );
	};

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
subtest details => sub {
	my $details = $class->new->get_modules_with_details( $file );
	my %details = map { $_->module, $_ } @$details;

	ok( $details{'Moose'}->direct, 'Moose is direct' );
	is( $details{'Moose'}->mechanism, undef, 'Moose has no mechanism' );
	ok( ! $details{'Moose'}->role, 'Moose is not a role' );

	foreach my $module ( @parents ) {
		ok( ! $details{$module}->direct, "$module is not direct" );
		is( $details{$module}->mechanism, 'extends', "$module comes from extends" );
		ok( ! $details{$module}->role, "$module is not a role" );
		}

	foreach my $module ( @roles ) {
		ok( ! $details{$module}->direct, "$module is not direct" );
		is( $details{$module}->mechanism, 'with', "$module comes from with" );
		ok( $details{$module}->role, "$module is a role" );
		}

	is( $details{'Role::Parens'}->content, q|with( 'Role::Parens' );|, 'content is the statement' );
	is_deeply( $details{'Role::Options'}->imports, [], 'There are no imports' );
	};

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
subtest nothing_there => sub {
	my $extor = $class->new;
	my @modules = $extor->get_modules( catfile( qw(corpus Repeated.pm) ) );
	is( scalar @modules, 3, 'Finds the same modules in a file without extends or with' );

	is( scalar( () = $extor->get_modules( 'not_there' ) ), 0, 'Missing file has no modules' );
	like( $extor->error, qr/does not exist/, 'Missing file gives right error' );
	};

done_testing();
