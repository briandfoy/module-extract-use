use v5.10;
use utf8;

package Module::Extract::Use::Moose;
use strict;
use warnings;

use base qw(Module::Extract::Use);

our $VERSION = '1.056';

=encoding utf8

=head1 NAME

Module::Extract::Use::Moose - Also discover the modules in extends and with

=head1 SYNOPSIS

	use Module::Extract::Use::Moose;

	my $extor = Module::Extract::Use::Moose->new;

	my $details = $extor->get_modules_with_details( $file );
	foreach my $detail ( @$details ) {
		next unless $detail->mechanism =~ /\A(?:extends|with)\z/;
		printf "%s comes from %s\n", $detail->module, $detail->mechanism;
		}

=head1 DESCRIPTION

This is a subclass of L<Module::Extract::Use> that also finds the
parent classes and roles in the C<extends> and C<with> statements that
L<Moose>, L<Moo>, and similar modules provide:

	extends 'Foo';
	with qw(Bar Baz);
	with 'Quux' => { -excludes => 'some_method' };

It has the same methods as L<Module::Extract::Use>. In the results
from C<get_modules_with_details>, these modules have a false value for
C<direct>, just like the ones from L<parent> and L<base>. Two other
methods tell you more:

	mechanism - the keyword that names the module, extends or with
	role      - true if the module is a role (it came from with)

=head2 Caveats

This does not check that the file uses L<Moose> or something like it,
and it only finds literal names at the start of the statement's
arguments. It can't find names in variables or expressions.

It ignores the options after a name, so C<version> is always undefined
for these modules, even if there's a C<-version>.

If the file has its own C<extends> or C<with> subroutine, this reports
any strings that look like module names in its arguments.

It misses some literal names:

	Code                            Finds  Misses      Why
	------------------------------  -----  ----------  ------------------------
	with $x, 'A::A';                       A::A        stops at the variable
	with 'A::A' . $x, 'B::B';              B::B        stops at the expression
	with 'A::A', $x, 'B::B';        A::A   B::B        stops at the variable
	with 'A::A' => $opts, 'B::B';   A::A   B::B        stops at the variable
	with Foo => { ... };                   Foo         the name isn't quoted
	with +( 'A::A', 'B::B' );              A::A, B::B  operator after with
	$cond and with 'A::A';                 A::A        with isn't first
	return with 'A::A';                    A::A        with isn't first
	class Foo extends A::A { }             A::A        MooseX::Declare syntax

=cut

sub _extra_load {
	my( $self, $Document ) = @_;

	# the keyword has to start the statement, which excludes hash keys
	# and method calls
	my $keywords = $Document->find(
		sub {
			my $sib;
			$_[1]->isa( 'PPI::Token::Word' ) &&
			$_[1]->content =~ /\A(?:extends|with)\z/ &&
			! $_[1]->sprevious_sibling &&
			( $sib = $_[1]->snext_sibling ) &&
			! $sib->isa( 'PPI::Token::Operator' )
			}
		);

	return [] unless $keywords;

	my @modules =
		map {
			my $keyword = $_;
			my( undef, @arguments ) = $keyword->parent->schildren;
			map {
				bless {
					content   => $keyword->parent->content,
					pragma    => '',
					direct    => 0,
					module    => $_,
					imports   => [],
					version   => undef,
					mechanism => $keyword->content,
					role      => $keyword->content eq 'with',
					}, 'Module::Extract::Use::Item';
				}
			grep { /\A[a-z_]\w*(?:::\w+)*\z/i }
			$self->_literal_names( @arguments );
			}
		@$keywords;

	\@modules;
	}

# Collect the strings until there's something that isn't part of a
# literal list, such as a variable or a trailing if.
sub _literal_names {
	my( $self, @nodes ) = @_;

	# with( ... ) only gets the things inside the parens
	@nodes = $nodes[0] if $nodes[0]->isa( 'PPI::Structure::List' );

	my @names;
	while( my $node = shift @nodes ) {
		# this is only part of an expression, such as 'Foo::' . $name
		last if
			@nodes &&
			$nodes[0]->isa( 'PPI::Token::Operator' ) &&
			$nodes[0]->content !~ /\A(?:,|=>|and|or|xor)\z/;

		# PPI can die if the code ends in the middle of a quote
		if( $node->isa( 'PPI::Token::QuoteLike::Words' ) ) {
			push @names, eval { $node->literal };
			}
		elsif( $node->isa( 'PPI::Token::Quote' ) ) {
			push @names, eval { $node->string };
			}
		elsif( $node->isa( 'PPI::Structure::List' ) or $node->isa( 'PPI::Statement' ) ) {
			unshift @nodes, $node->schildren;
			}
		# the options for the previous name
		elsif( $node->isa( 'PPI::Structure' ) and $node->start eq '{' ) {
			next;
			}
		elsif( $node->isa( 'PPI::Token::Operator' ) and $node->content =~ /\A(?:,|=>)\z/ ) {
			next;
			}
		else {
			last;
			}
		}

	@names;
	}

=head1 SEE ALSO

L<Module::Extract::Use>

=head1 SOURCE AVAILABILITY

The source code is on GitHub:

	https://github.com/briandfoy/module-extract-use

=head1 AUTHOR

brian d foy, C<< <briandfoy@pobox.com> >>

=head1 COPYRIGHT AND LICENSE

Copyright © 2026-2027, brian d foy C<< <briandfoy@pobox.com> >>. All rights reserved.

This project is under the Artistic License 2.0.

=cut

1;
