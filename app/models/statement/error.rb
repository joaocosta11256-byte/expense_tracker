# Messages are fixed text: a statement's content must never end up in a log or an error page.
class Statement::Error < StandardError
end
