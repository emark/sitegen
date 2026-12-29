use Mojo::Base -strict;
use Mojo::File qw(tempfile);

use Test::More;
use Test::Mojo;

my $t = Test::Mojo->new('Sitegen');

# 1
$t->post_ok('/admin/' => form => {login => 'dev', pass => 'dev'})
# 2
	->status_is(302)
# 3
	->header_is(location => '/admin/dashboard/');

# 4
{
	local $t->app->config->{log_upd} = tempfile()->spew("Обновлено", 'UTF-8');
	$t->get_ok('/admin/dashboard/');
}
# 5
subtest 'Dashboard shows the UTF-8 update log' => sub {
	$t->status_is(200)->text_is('pre small' => 'Log: Обновлено');
};

# 6
$t->post_ok('/admin/p/add/' => form => {url => 'test'})
# 7
	->status_is(302)
# 8
	->header_is(location => '/admin/dashboard/');

# 9
$t->post_ok('/admin/p/delete/' => form => {url => 'test', confirm => 1})
# 10
	->status_is(302)
# 11
	->header_is(location => '/admin/dashboard/');

# 12
$t->get_ok('/admin/calls/')
# 13
	->status_is(200);

# 14
$t->get_ok('/admin/calls/0')
# 15
	->status_is(200);

# 16
$t->get_ok('/admin/logout/')
# 17
	->status_is(302);

# 18
$t->get_ok('/gallery.html')
# 19
	->status_is(200);

# 20
$t->get_ok('/rentals/0-0.html')
# 21
	->status_is(200);

# 22
my $token = $t->ua->get('/booking.html')->res->dom->at('[name=csrf_token]')->val;
$t->post_ok('/booking.html' => form => {guests_num => 1, from_date => "01-01-1900", from_time => 12, till_date => "02-01-1900", till_time => 12, option_of_living => 1300, customer_name => "Bob", customer_phone => "+79876543210", customer_email => "testmail\@mail.net", persdata_agreement => 1, notify_agreement => 1, csrf_token => $token})
# 23
	->status_is(302)
# 24
	->header_is(location => '/booking/success.html');

done_testing();
