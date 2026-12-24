use v5.10;
use utf8;

package Module::Extract::Use;
use strict;

use warnings;
no warnings;

our $VERSION = '1.056';

=encoding utf8

=head1 NAME

Module::Extract::Use - Discover the modules a module explicitly uses

=head1 SYNOPSIS

	use Module::Extract::Use;

	my $extor = Module::Extract::Use->new;

	my @modules = $extor->get_modules( $file );
	if( $extor->error ) { ... }

	my $details = $extor->get_modules_with_details( $file );
	foreach my $detail ( @$details ) {
		printf "%s %s imports %s\n",
			$detail->module, $detail->version,
			join ' ', @{ $detail->imports }
		}

=head1 DESCRIPTION

Extract the names of the modules used in a file using a static
analysis. Since this module does not run code, it cannot find dynamic
uses of modules, such as C<eval "require $class">. It only reports modules
that the file loads directly, are in the import lists for L<parent>
or L<base>, or are in the C<:isa> of a C<class>.

The module can handle the conventional inclusion of modules with either
C<use> or C<require> as the statement:

	use Foo;
	require Foo;

	use Foo 1.23;
	use Foo qw(this that);

It now finds C<require> as an expression, which is useful to lazily
load a module once (and may be faster):

	sub do_something {
		state $rc = require Foo;
		...
		}

It does not find a C<require> that has parentheses, such as
C<require(Foo)>.

Additionally, it finds module names used with C<parent> and C<base>,
either of which establishes an inheritance relationship:

	use parent qw(Foo);
	use base qw(Foo);

It does this even with C<-norequire>, although nothing loads the module
in that case. It also finds the superclass of a C<class>:

	class Bar :isa(Foo) { ... }

In the case of namespaces found in C<base>, C<parent>, or C<:isa>, the
value of the C<direct> method is false. In all other cases, it is true.
You can then skip those namespaces:

	my $details = $extor->get_modules_with_details( $file );
	foreach my $detail ( @$details ) {
		next unless $detail->direct;

		...
		}

This module does not discover runtime machinations to load something,
such as string evals:

	eval "use Foo";

	my $bar = 'Bar';
	eval "use $bar";

If you want that, you might consider L<Module::ExtractUse> (a confusingly
similar name).

To also find the modules in the C<extends> and C<with> statements from
L<Moose> and similar modules, use the L<Module::Extract::Use::Moose>
subclass.

=cut

=over 4

=item new

Makes an object. The object doesn't do anything just yet, but you need
it to call the methods.

=cut

sub new {
	my $class = shift;

	my $self = bless {}, $class;

	$self->init;

	$self;
	}

=item init

Set up the object. You shouldn't need to call this yourself.

=cut

sub init {
	$_[0]->_clear_error;
	}

=item get_modules( FILE )

Returns a list of namespaces explicitly use-d in FILE. Returns the
empty list if the file does not exist or if it can't parse the file.

Each used namespace is only in the list once even if it is used
multiple times in the file. The order of the list does not correspond to
anything so don't use the order to infer anything.

=cut

sub get_modules {
	my( $self, $file ) = @_;

	$self->_clear_error;

	my $details = $self->get_modules_with_details( $file );

	my %Seen;
	my @modules = grep { ! $Seen{$_}++ } map { $_->module } @$details;

	@modules;
	}

=item get_modules_with_details( FILE )

Returns an array reference of objects for the namespaces explicitly
used in FILE. Each object has these methods:

	module    - the namespace, always defined
	version   - defined if a module version was specified
	imports   - an array reference to the import list
	pragma    - true if the module thinks this namespace is a pragma
	direct    - false if the module name came from parent, base, or :isa
	mechanism - what named the module: use, no, require, parent, base,
	            or isa
	content   - the text that has the namespace

The import list has only the literal values, so it doesn't have the
ones from variables or expressions.

There's one object for each namespace and mechanism, so a file that has
both C<use Foo> and C<use parent 'Foo'> has two for C<Foo>. If the same
mechanism names it more than once, the object is for the first one. The
order of the list does not correspond to anything so don't use the
order to infer anything.

=cut

sub get_modules_with_details {
	my( $self, $file ) = @_;

	$self->_clear_error;

	my $modules = $self->_get_ppi_for_file( $file );
	return [] unless defined $modules;

	$modules;
	}

sub _get_ppi_for_file {
	my( $self, $file ) = @_;

	unless( -e $file ) {
		$self->_set_error( ref( $self ) . ": File [$file] does not exist!" );
		return;
		}

	require PPI;

	my $Document = eval { PPI::Document->new( $file ) };
	unless( $Document ) {
		$self->_set_error( ref( $self ) . ": Could not parse file [$file]" );
		return;
		}

	# this handles the
	#   use Foo;
	#   use Bar;
	my $regular_modules = $self->_regular_load( $Document );

	# this handles
	#   use parent qw(...)
	my $isa_modules      = $self->_isa_load( $regular_modules );

	# this handles
	#   my $rc = require Foo;
	my $expression_loads = $self->_expression_load( $Document );

	# this handles
	#   class Foo :isa(Bar)
	my $class_loads      = $self->_class_load( $Document );

	# this handles anything that a subclass wants to add
	my $extra_loads      = $self->_extra_load( $Document );

	# keep one for each way that something loads the module
	my %Seen;
	my @modules =
		grep { ! $Seen{ $_->module }{ $_->mechanism }++ }
		map { @$_ }
		$regular_modules,
		$isa_modules,
		$expression_loads,
		$class_loads,
		$extra_loads
		;

	return \@modules;
	}

sub _regular_load {
	my( $self, $Document ) = @_;

	my $modules = $Document->find(
		sub {
			$_[1]->isa( 'PPI::Statement::Include' )
			}
		);

	return [] unless $modules;

	my @modules =
		map  {
			# the arguments for a require are really things like a trailing if
			my @arguments = $_->type eq 'require' ? () : $_->arguments;
			my $hash = bless {
				direct    => 1,
				mechanism => $_->type,
				content   => $_->content,
				pragma    => $_->pragma,
				module    => $_->module,
				imports   => [ $self->_list_contents( @arguments ) ],
				version   => $self->_version( $_->module_version ),
				}, 'Module::Extract::Use::Item';
			}
		grep { $_->module }
		@$modules;

	\@modules;
	}

sub _isa_load {
	my( $self, $modules ) = @_;
	my @isa_modules =
		map {
			my $m = $_;
			map {
				bless {
					content   => $m->content,
					pragma    => '',
					direct    => 0,
					mechanism => $m->module,
					module    => $_,
					imports   => [],
					version   => undef,
					}, 'Module::Extract::Use::Item';
				}
			# skip options, such as -norequire, and interpolated names
			grep { /\A[a-z_]\w*(?:::\w+)*\z/i } @{ $m->imports };
			}
		grep { $_->mechanism eq 'use' }
		grep { $_->module eq 'parent' or $_->module eq 'base' }
		@$modules;

	\@isa_modules;
	}

sub _expression_load {
	my( $self, $Document ) = @_;

	my $in_statements = $Document->find(
		sub {
			my( $sib, $prev );
			$_[1]->isa( 'PPI::Token::Word' ) &&
			$_[1]->content eq 'require' &&
			! ( ( $prev = $_[1]->sprevious_sibling ) && $prev->content eq '->' ) &&
			( $sib = $_[1]->snext_sibling() ) &&
			$sib->isa( 'PPI::Token::Word' )
			}
		);

	return [] unless $in_statements;

	my @modules =
		map {
			bless {
				content   => $_->parent->content,
				pragma    => undef,
				direct    => 1,
				mechanism => 'require',
				module    => $_->snext_sibling->content,
				imports   => [],
				version   => undef,
				}, 'Module::Extract::Use::Item';
			}
		@$in_statements;

	\@modules;
	}

sub _class_load {
	my( $self, $Document ) = @_;

	my $isas = $Document->find(
		sub {
			my $sib;
			$_[1]->isa( 'PPI::Token::Word' ) &&
			$_[1]->content eq 'isa' &&
			( $sib = $_[1]->snext_sibling ) &&
			$sib->isa( 'PPI::Structure::List' ) &&
			$self->_class_declaration( $_[1] )
			}
		);

	return [] unless $isas;

	my @modules =
		map {
			my( $module, $version ) =
				map { $_->schildren }
				$_->snext_sibling->schildren;
			! $module ? () : bless {
				content   => $self->_class_declaration( $_ ),
				pragma    => '',
				direct    => 0,
				mechanism => 'isa',
				module    => $module->content,
				imports   => [],
				version   => $self->_version( $version ),
				}, 'Module::Extract::Use::Item';
			}
		@$isas;

	\@modules;
	}

# PPI doesn't know about class, and puts the class body and anything
# after it in the same statement. Go backward from the isa to get only
# the text of its declaration, or undef if it isn't in one.
sub _class_declaration {
	my( $self, $isa ) = @_;

	my $colon = $isa->sprevious_sibling;
	return undef unless $colon && $colon->content =~ /:\z/;

	my $text = $isa->content . $isa->snext_sibling->content;
	my $node = $isa;
	while( $node = $node->previous_sibling ) {
		return undef if $node->isa( 'PPI::Structure::Block' ) or $node->content eq '?';
		$text = $node->content . $text;
		return $text if $node->isa( 'PPI::Token::Word' ) && $node->content eq 'class';
		}

	return undef;
	}

sub _extra_load { [] }

BEGIN {
package Module::Extract::Use::Item;

sub direct  { $_[0]->{direct}  }
sub content { $_[0]->{content} }
sub pragma  { $_[0]->{pragma}  }
sub module  { $_[0]->{module}  }
sub imports { $_[0]->{imports} }
sub version { $_[0]->{version} }

sub mechanism { $_[0]->{mechanism} }

# only the things from Module::Extract::Use::Moose have this
sub role      { $_[0]->{role}      }
}

# Only the arguments that are literals by themselves count, so this
# ignores expressions such as $dir . '/lib'. PPI can die if the
# code ends in the middle of a quote.
sub _list_contents {
	my( $self, @nodes ) = @_;

	my @arguments = [];
	foreach my $node ( @nodes ) {
		if( $node->isa( 'PPI::Token::Operator' ) && $node->content =~ /\A(?:,|=>)\z/ ) {
			push @arguments, [];
			}
		else {
			push @{ $arguments[-1] }, $node;
			}
		}

	map {
		  $_->isa( 'PPI::Token::QuoteLike::Words' ) ? eval { $_->literal }
		: $_->isa( 'PPI::Token::Quote' )            ? eval { $_->string }
		: $_->isa( 'PPI::Token::Word' )             ? grep( { /\A-/ } $_->content )
		: $_->isa( 'PPI::Structure::List' )         ? $self->_list_contents( $_->schildren )
		: $_->isa( 'PPI::Statement' )               ? $self->_list_contents( $_->schildren )
		:                                             ()
		}
	map { $_->[0] }
	grep { @$_ == 1 }
	@arguments;
	}

# The literal for a v-string is the unprintable string, so use its text.
sub _version {
	my( $self, $node ) = @_;

	return undef unless $node && $node->isa( 'PPI::Token::Number' );

	my $version = $node->isa( 'PPI::Token::Number::Version' )
		? $node->content : $node->literal;

	$version || undef;
	}

=item error

Return the error from the last call to C<get_modules> or
C<get_modules_with_details>.

=cut

sub _set_error   { $_[0]->{error} = $_[1]; }

sub _clear_error { $_[0]->{error} = '' }

sub error        { $_[0]->{error} }

=back

=head1 SEE ALSO

L<Module::ScanDeps>, L<Module::Extract>

=head1 SOURCE AVAILABILITY

The source code is on GitHub:

	https://github.com/briandfoy/module-extract-use

=head1 AUTHOR

brian d foy, C<< <briandfoy@pobox.com> >>

=head1 COPYRIGHT AND LICENSE

Copyright © 2008-2027, brian d foy C<< <briandfoy@pobox.com> >>. All rights reserved.

This project is under the Artistic License 2.0.

=cut

1;
