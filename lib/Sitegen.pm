package Sitegen;
use Mojo::Base 'Mojolicious', -base, -signatures;
use DBIx::Custom;

my $config = '';

has 'dbh' => sub {
	my $self = shift;
	
	my $dbi = DBIx::Custom->connect(
			dsn => $config->{dsn},
			user => $config->{dbuser},
			password => $config->{dbpassword},
			option => {sqlite_unicode => 1}
	);

	return $dbi;
};

# This method will run once at server start
sub startup {
	my $self = shift;
	$config = $self->plugin('Config');
	$self->mode($config->{mode});
	$self->secrets([$config->{secrets}]);	

	my $r = $self->routes;
	
	# Administrative
	$r->any('/admin/')->to('admin#auth');
	$r->get('/admin/logout/')->to('admin#logout');
	$r->get('/admin/dashboard/')->to('admin#dashboard');
	$r->get('/admin/editor/')->to('admin#editor');
	$r->get('/admin/editor/preview/:url' => [format => ['html']])->to('generate#page');
	$r->post('/admin/upload/')->to('admin#upload');
	$r->post('/admin/import/')->to('admin#import');
	$r->post('/admin/update/')->to('admin#update');
	$r->post('/admin/p/add/')->to('admin#add');
	$r->post('/admin/p/delete/')->to('admin#delete');
	$r->get('/admin/p/view/')->to('admin#view');
	$r->post('/admin/p/save/')->to('admin#save');
	$r->get('/admin/calls/')->to('admin#calls');
	$r->get('/admin/calls/:id')->to('admin#calls_id');
	
	# Routes to dynamic pages
	$r->get('/gallery' => [format => ['html']])->to('photo#gallery');

	$r->get('/booking' => [format => ['html']])->to('booking#filling_form');
	$r->post('/booking' => [format => ['html']])->to('booking#checking_data');
	$r->get('/booking/success' => [format => ['html']])->to('booking#success');
	$r->get('/booking/api' => [format => ['json']])->to('booking#api_get');

	# Routes to static pages
	$r->get('/sitemap' => [format => ['xml']])->to('generate#sitemap');
	$r->get('/:url' => [format => ['html']])->to('generate#page');

	#Routes for rentals dynamic pages
	$r->get('/rentals/:url' => [url =>qr/\d\-\d+/], [format => ['html']])->to('rentals#show');
	
	$self->hook(before_dispatch => sub {
        my $self = shift;
        $self->req->url->base(Mojo::URL->new($config->{url}));
    }) if $self->mode eq 'production';
}

1;
