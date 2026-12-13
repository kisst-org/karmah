Idea is to merge markdown documentation and code.

This should be doable when marking code blocks in markdown with special comments.
Comments can be formatted in several ways, see https://stackoverflow.com/questions/4823468/comments-in-markdown

Either as html comments
```
<!-- this is a html comment -->
```
Or with a special construct that is not visible in rendered html
```
Preceed a comment with an empty line:

[comment]: # (This comment will not be rendered to html)
```
