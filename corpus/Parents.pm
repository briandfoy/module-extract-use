package Parents;
use parent 'Several::One', "Several::Two";
use base qw(Mixed::One), 'Mixed::Two';

package Parents::Lists;
use parent ('List::One', qw(List::Two));

package Parents::Options;
use parent -norequire, 'Option::Bareword';
use parent '-norequire', 'Option::Quoted';
use parent qw(-norequire Option::Words);

package Parents::NotKnown;
use parent "Not::$interpolated";
use parent 'Not::Prefix' . $name;
no parent 'Not::Loaded';

class Parents::Class :isa(Class::Block) {
	method isa_check { $self->isa( 'Not::Method' ) }
	}
class Parents::Second 1.23 :isa(Class::Second v1.2.3) { }
class Parents::Statement : isa( Class::Statement 1.5 );
class Parents::NoParent { }

my $x = $y ? $z : isa( Not::Ternary );

1;
