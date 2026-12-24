package Mechanisms;
use Foo;
use Foo;
use parent 'Foo';
use base 'Foo';
require Foo;
my $rc = require Foo;
no Foo;

package Mechanisms::Other;
use parent 'Foo';

require OnlyRequire if $x eq 'not_an_import';

1;
