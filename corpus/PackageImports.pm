use URI;
use CGI qw(:standard);
use LWP::Simple 1.23 qw(getstore);
use File::Basename ('basename', 'dirname');
use File::Spec::Functions qw(catfile rel2abs);
use autodie ':open';
use strict q'refs';
use warnings q<redefine>;
use Buster "brush";
use Mimi qq{string};
use Ginger 'one', "two", qw(three four), -five;
use Roscoe dirname( 'not' ) . 'this', { nor => 'this' }, 'just_this';

my $cat = 'Buster';

1;
