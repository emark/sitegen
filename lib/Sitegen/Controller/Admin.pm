package Sitegen::Controller::Admin;
use Mojo::Base 'Mojolicious::Controller';
use Mojo::JSON qw(from_json);

has 'login' => sub{
	my $self = shift;	
	return $self->session->{auth} ? 1 : $self->redirect_to('/admin/');
};

my $VERSION = 'v1.11';
my $GIT = 'https://github.com/emark/sitegen/releases/latest/';

sub auth {
	my $self = shift;
	my $config = $self->config;
	my $param = $self->req->params->to_hash();
	if($param->{login} && $param->{pass}){ 
		if($param->{login} eq $config->{login} && $param->{pass} eq $config->{pass}){
			$self->session->{auth} = 'true';
			$self->redirect_to('/admin/dashboard/');
		}
	}
}

sub logout {
	my $self = shift;
	my $config = $self->config;
	delete $self->session->{auth};

	$self->redirect_to('/admin/');
}

sub dashboard {
	my $self = shift;
	$self->login;

	my $config = $self->config;

	my $urls = $self->app->dbh->select(
		table =>  $config->{prefix}.$config->{sitename},
		column => 'url',
	)->values;

	my $calls = $self->app->dbh->select(
		table =>  $config->{prefix}.$config->{sitename}.'_book',
		column => 'id',
		where => {read => 0},
	)->values;

	# Get information about site updates
	my $update = (-e -f -r $config->{update}) ? "Running" : "Complete";
	my $log_upd;
	open (LOG, "<", $config->{log_upd}) || die "Can't open logfile: $config->{update}";
		while(<LOG>){
			$log_upd.= $_;
		};
	close LOG;

	$self->render(
		urls => $urls,
		update => $update,
		version => $VERSION,
		gitrepo => $GIT,
		log_upd => $log_upd,
		calls => $calls,
	);
}

sub view {
	my $self = shift;
	$self->login;

	my $config = $self->config;
	my $url = $self->param('url');

	$self->redirect_to("/$url.html");
}

sub add(){
    my $self = shift;
	$self->login;

    my $url = $self->param('url');
	my $config = $self->config;
	my $check_url = 0;
	my $alert = {
		type => '', 
		text => '',
	};

	if($url){
		$url=~s/[^a-z]+//g;
		my $check_url = $self->app->dbh->select(
			column => ['url'],
	        table => $config->{prefix}.$config->{sitename},
			where => {'url' => $url},
		)->value;
		if(!$check_url){
			if (mkdir $config->{downloads}.$url){
			    $self->app->dbh->insert(
					{
						url => $url,
						meta => 'template:simple%title:TITLE%description:DESCRIPTION%keywords:KEYWORDS',
						content => 'text:TEXT',
					},
	    		    table => $config->{prefix}.$config->{sitename},
		    	);

				$alert = {
					type => 'success',
					text => "Page $url was successfully created.\nDirectory for uploading was created"
				};
			}else{
				$alert = {
					type => 'warning',
					text => "\nPage was not created. Error to create uploading directory",
				};
			};
		}else{
			$alert = {
				type => 'warning',
				text => "Page $check_url already exists"
			};
		};
	
	}else{
		$alert = {
			type => 'warning',
			text => "Error! Empty url"
		};

	};
	
    $self->flash(
		alert => $alert,
	);
	$self->redirect_to('/admin/dashboard/');
}

sub delete(){
	my $self = shift;
	$self->login;

	my $url = $self->param('url');	
	my $confirm = $self->param('confirm') || 0;
	my $config = $self->config;
	my $rmdir = 0;
	my @files = glob ($config->{downloads}.$url."/*.*");
	my $static_file = $config->{static}.$url.$config->{static_extension};
	my $alert = {
		type => 'success',
		text => "Page $static_file was deleted"
	};

	if($confirm){
		unlink @files if @files;
		$rmdir = rmdir $config->{downloads}.$url;

		if($rmdir){
			$self->app->dbh->delete(
				table => $config->{prefix}.$config->{sitename},
				where => {url => $url},
			);
			#Delete static html file
			unlink $static_file;
		}else{
			$alert = {
				type => 'danger',
				text => "Can't remove page $url. Error: $! $config->{downloads}"
			};

		};

	}else{
		$alert = {
			type => 'warning',
			text => 'Please, confirm page deleting'
		};

	};

	$self->flash( 
		alert => $alert
	);
	$self->redirect_to('/admin/dashboard/');
}

sub import {
	my $self = shift;
	$self->login;

	my $source = $self->param('source');
	$source = $source->slurp;
	my $config = $self->config;
	my @pages = split(/\n/, $source);

	foreach my $page (@pages){
		my %page = ();
		($page{url},$page{meta},$page{content}) = split(/\t/, $page);

		if($page{url}){
			my $check_url = $self->app->dbh->select(
				column => ['url'],
	    	    table => $config->{prefix}.$config->{sitename},
				where => {'url' => $page{url}},
			)->value;

			if(!$check_url){
			    $self->app->dbh->insert(
					{%page},
	    	    	table => $config->{prefix}.$config->{sitename},

		    	);
				mkdir $config->{downloads}.$page{url};

			}else{
				$self->app->dbh->update(
					{%page},
					where => {url => $page{url}},
					table => $config->{prefix}.$config->{sitename},

				);
			};
		};
	};
	
	$self->flash(
		alert => {
			type => 'success',
			text => "Import success. Processed ".@pages." pages"
		}, 
	);

	$self->redirect_to('/admin/dashboard/');
}

sub editor {
	my $self = shift;
	$self->login;
	return if $self->res->is_redirect;

	my $url = $self->param('url');
	unless (defined $url && $url =~ /\S/) {
		$self->flash(alert => {
			type => 'warning',
			text => 'Select a page to edit or export.',
		});
		return $self->redirect_to('/admin/dashboard/');
	}

	my $config = $self->config;
	my $export = $self->param('export');

 	my $page = $self->app->dbh->select(
 		table => $config->{prefix}.$config->{sitename},
		where => {url => $url}

	 	)->fetch_hash;

	my $path = $config->{downloads}.$url.'/';
	my @files = glob ($path."*");
	foreach my $file (@files){
		$file =~s /$path//;
		utf8::decode($file);
	};
	my $files = \@files;
	
	if($page){
		if($export){
			$self->res->headers->content_disposition('attachment; filename="export.csv"');
			$self->render(
				page => $page, 
				format => 'csv',
				template => 'admin/export',
			);

		}else{
			$self->render(
				page => $page,
				files => $files,
				saved => 0,
				removed => 0,
				template => 'admin/editor',
			);
		};
	}else{
		$self->render(
			text => "Not found url: $url",
			format => "txt",
		);	
	};
}

sub upload {
	my $self = shift;
	$self->login;

	my $config = $self->config;
	my $downloads = $config->{downloads};
	my $url = $self->param('url');
	my $uploads = $self->param('source');
	my $alert = {
		type => 'success',
		text => 'File(s) sucessfully uploaded',
	}; 

	if ($uploads->filename){
		foreach my $upload (@{$self->req->every_upload('source')}){
			$upload->move_to($downloads.$url.'/'.$upload->filename);

		};
	}else{
		$alert = {
			type => 'warning',
			text => "Empty filename",
		};
	};

	$self->flash(
		alert => $alert
	);
	$self->redirect_to('/admin/dashboard/');
}

sub save {
	my $self = shift;
	$self->login;

	my $url = $self->param('url');
	my $set_url = $self->param('set_url');
	$set_url = $set_url ? $set_url : $url; #Set set_url as url if empty
	my $meta = $self->param('meta');
	my $content = $self->param('content');
	my $file = $self->param('file');
	my $remove = $self->param('remove');
	my $config = $self->config;
	
	if($set_url ne $url){#Rename uploading directory
		rename ($config->{'downloads'}.$url, $config->{'downloads'}.$set_url);		

	};

	my $page = {
		url => $set_url,
		meta => $meta,
		content => $content
	};
	my $result = $self->app->dbh->update(
		$page,
		table => $config->{prefix}.$config->{sitename},
		where => {url => $url}
	);

	if($remove){
		unlink $config->{'downloads'}.$url."/$file" or warn "Couldn't delete file $file";
		$remove = $file;
	}else{
		$remove = 0;
		
	};

	my $path = $config->{downloads}.$url.'/';
	my @files = glob ($path."*.*");
	foreach my $file (@files){
		$file =~s /$path//;
		utf8::decode($file);
	};

	my $files = \@files;
	
	$self->render(
		page => $page,
		saved => 1,
		removed => $remove,
		files => $files,
		template => 'admin/editor'
	);
}

sub update {
	my $self = shift;
	$self->login;

	my $config = $self->config;
	my @urls = $self->app->dbh->select(
		table =>  $config->{prefix}.$config->{sitename},
		column => ['url'],
	)->flat;
	
	open (CRON, "> $config->{update}") || die "Can't open file: $config->{update}";
	foreach my $url (@urls){
		print CRON $url.".html\n";
	};
	close (CRON);

	$self->flash(
		alert => {
			type => 'success',
			text => "Set cron schedule."
		}, 
	);

	$self->redirect_to('/admin/dashboard/');
}

sub calls {
	my $self = shift;
	$self->login;

	my $config = $self->config;
	my $calls = $self->app->dbh->select(
		table =>  $config->{prefix}.$config->{sitename}.'_book',
	)->fetch_hash_all;

	$self->render(
		template => '/admin/calls/calls',
		calls => $calls,
	);
}

sub calls_id {
	my $self = shift;
	$self->login;

	my $config = $self->config;
	my $call_id = $self->param('id');
	my $call = $self->app->dbh->select(
		column => ['call'],
		table =>  $config->{prefix}.$config->{sitename}.'_book',
		where => {id => $call_id},
	)->fetch;

	if ($call->[0]) {	
		$call = from_json $call->[0];
	}else{
		$call = {'empty' => 1, id => $call_id}; # Fixed error with id = 0 in template
	};

	$self->render(
		template => '/admin/calls/calls_id',
		call => $call,
	);
}

1;
