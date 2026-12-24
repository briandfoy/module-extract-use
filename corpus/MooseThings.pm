package MooseThings;
use Moose;

extends 'Parent::One', "Parent::Two";

with 'Role::Single';
with qw(Role::Words1 Role::Words2);
with( 'Role::Parens' );
with
	'Role::Options' => { -excludes => 'not_a_role', -alias => { this => 'that' } },
	'Role::AfterOptions' => { -version => '1.23' };
with 'Role::Conditional' if $ENV{MODE} eq 'not_a_role';

package MooseThings::Other;
use Moose;

extends( 'Parent::Three' );
with 'Role::Single';

# none of these are extends or with statements
my %hash = ( with => 'Not::HashKey', extends => 'Not::HashKey' );
$object->with( 'Not::Method' );
$object->extends( 'Not::Method' );

# these aren't known until runtime
with "Not::$interpolated";
with map { "Not::$_" } qw(Not::Mapped);
extends $parent;
extends 'Not::Prefix' . $name;
with( 'Not::Prefix' . $name );

# the parens have all of the arguments
with ('Role::OnlyParens'), 'Not::Argument';

1;
