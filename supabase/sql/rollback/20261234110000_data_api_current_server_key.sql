-- Way back for 20261234110000: the data API takes every kind of server key again.
alter role authenticator reset pgrst.db_pre_request;
notify pgrst, 'reload config';
